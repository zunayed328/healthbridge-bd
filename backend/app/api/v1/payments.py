import uuid
from decimal import Decimal, InvalidOperation
from urllib.parse import parse_qs

import httpx
from fastapi import APIRouter, Depends, HTTPException, Query, Request
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.models.design_batch2 import Appointment, MedicineOrder
from app.models.payment import PaymentTransaction
from app.models.pharmacy import Pharmacy
from app.models.user import User
from app.schemas.payments import (
    PaymentInitRequest,
    PaymentValidateRequest,
    SandboxPaymentComplete,
)

router = APIRouter(prefix="/payments", tags=["Payments"])


def _gateway_base_url() -> str:
    if settings.SSLCOMMERZ_IS_SANDBOX:
        return "https://sandbox.sslcommerz.com"
    return "https://securepay.sslcommerz.com"


def _has_gateway_credentials() -> bool:
    return bool(settings.SSLCOMMERZ_STORE_ID and settings.SSLCOMMERZ_STORE_PASSWD)


async def _owned_target(
    payload: PaymentInitRequest,
    user: User,
    db: AsyncSession,
):
    model = Appointment if payload.target_type == "appointment" else MedicineOrder
    item = await db.scalar(
        select(model)
        .where(model.id == payload.target_id, model.user_id == user.id)
        .with_for_update()
    )
    if item is None:
        raise HTTPException(status_code=404, detail="Payment target not found")
    if payload.target_type == "order" and getattr(item, "payment_method", None) == "cod":
        raise HTTPException(
            status_code=409,
            detail="Cash-on-delivery orders are not payable through SSLCommerz",
        )
    if item.payment_status == "paid":
        raise HTTPException(status_code=409, detail="This target is already paid")
    amount = Decimal(item.fee if payload.target_type == "appointment" else item.total)
    if amount <= 0:
        raise HTTPException(
            status_code=422,
            detail="Payment cannot be initiated for a zero or negative amount",
        )
    return item, amount


def _payment_payload(payment: PaymentTransaction, checkout_url: str | None) -> dict:
    notice = (
        "Sandbox - demo, no real money."
        if payment.mode == "sandbox_simulation" or payment.mode == "sslcommerz_sandbox"
        else "Payment status is confirmed by SSLCommerz server validation."
    )
    return {
        "payment_id": str(payment.id),
        "transaction_id": payment.tran_id,
        "target_type": payment.target_type,
        "target_id": str(payment.target_id),
        "amount": float(payment.amount),
        "currency": payment.currency,
        "status": payment.status,
        "mode": payment.mode,
        "checkout_url": checkout_url,
        "notice": notice,
    }


@router.post("/sslcommerz/init", status_code=201)
async def init_sslcommerz_payment(
    payload: PaymentInitRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    target, amount = await _owned_target(payload, current_user, db)
    mode = (
        "sslcommerz_live"
        if _has_gateway_credentials() and not settings.SSLCOMMERZ_IS_SANDBOX
        else "sslcommerz_sandbox"
        if _has_gateway_credentials()
        else "sandbox_simulation"
    )
    if mode == "sslcommerz_live":
        if payload.target_type == "appointment":
            raise HTTPException(
                status_code=409,
                detail=(
                    "Live charges are disabled for sample-doctor appointments; "
                    "use sandbox until real doctor booking is enabled."
                ),
            )
        pharmacy = await db.get(Pharmacy, target.pharmacy_id)
        if pharmacy is None or not pharmacy.is_verified:
            raise HTTPException(
                status_code=409,
                detail=(
                    "Live charges require an admin-verified partner pharmacy; "
                    "use sandbox for sample listings."
                ),
            )
    if mode != "sandbox_simulation" and not current_user.phone_number:
        raise HTTPException(
            status_code=422,
            detail="Add a phone number to your account before checkout",
        )
    payment = None
    if target.payment_status == "initiated":
        # The user left an earlier checkout. Resume the simulator attempt, or
        # close the gateway attempt, because its session cannot be reopened.
        previous = await db.scalar(
            select(PaymentTransaction)
            .where(
                PaymentTransaction.user_id == current_user.id,
                PaymentTransaction.target_type == payload.target_type,
                PaymentTransaction.target_id == payload.target_id,
                PaymentTransaction.status == "pending",
            )
            .order_by(PaymentTransaction.created_at.desc())
            .limit(1)
            .with_for_update()
        )
        if previous is not None:
            if mode == previous.mode == "sandbox_simulation":
                payment = previous
            else:
                previous.status = "cancelled"
    elif payload.target_type == "order":
        payment = await db.scalar(
            select(PaymentTransaction)
            .where(
                PaymentTransaction.user_id == current_user.id,
                PaymentTransaction.target_type == "order",
                PaymentTransaction.target_id == payload.target_id,
                PaymentTransaction.status == "pending",
                PaymentTransaction.mode == "order_pending",
            )
            .with_for_update()
        )
    if payment is None:
        payment = PaymentTransaction(
            user_id=current_user.id,
            target_type=payload.target_type,
            target_id=payload.target_id,
            amount=amount,
            tran_id=f"HB{uuid.uuid4().hex[:30].upper()}",
            status="pending",
            mode=mode,
        )
        db.add(payment)
    else:
        payment.mode = mode
    target.payment_status = "initiated"
    await db.commit()
    await db.refresh(payment)

    if mode == "sandbox_simulation":
        return _payment_payload(payment, None)

    base_url = settings.PUBLIC_API_URL.rstrip("/")
    callback_url = f"{base_url}/api/v1/payments/sslcommerz/callback"
    user_name = current_user.full_name or "HealthBridge customer"
    user_phone = current_user.phone_number
    fields = {
        "store_id": settings.SSLCOMMERZ_STORE_ID,
        "store_passwd": settings.SSLCOMMERZ_STORE_PASSWD,
        "total_amount": str(amount),
        "currency": "BDT",
        "tran_id": payment.tran_id,
        "success_url": f"{callback_url}?result=success",
        "fail_url": f"{callback_url}?result=fail",
        "cancel_url": f"{callback_url}?result=cancel",
        "ipn_url": f"{callback_url}?result=ipn",
        "cus_name": user_name,
        "cus_email": current_user.email,
        "cus_phone": user_phone,
        "cus_add1": "Not provided",
        "cus_city": "Not provided",
        "cus_country": "Bangladesh",
        "shipping_method": "NO",
        "product_name": "HealthBridge BD service",
        "product_category": (
            "Doctor appointment"
            if payload.target_type == "appointment"
            else "Pharmacy order"
        ),
        "product_profile": "general",
    }
    try:
        async with httpx.AsyncClient(timeout=12) as client:
            response = await client.post(
                f"{_gateway_base_url()}/gwprocess/v4/api.php",
                data=fields,
            )
        response.raise_for_status()
        gateway_response = response.json()
    except (httpx.HTTPError, ValueError) as error:
        payment.status = "failed"
        target.payment_status = "failed"
        await db.commit()
        raise HTTPException(
            status_code=502,
            detail="SSLCommerz checkout could not be initialized",
        ) from error
    checkout_url = gateway_response.get("GatewayPageURL")
    if gateway_response.get("status") != "SUCCESS" or not checkout_url:
        payment.status = "failed"
        target.payment_status = "failed"
        await db.commit()
        raise HTTPException(
            status_code=502,
            detail="SSLCommerz did not return a valid checkout session",
        )
    payment.gateway_session_key = gateway_response.get("sessionkey")
    await db.commit()
    await db.refresh(payment)
    return _payment_payload(payment, checkout_url)


async def _verify_gateway_payment(
    payment: PaymentTransaction,
    val_id: str,
) -> dict:
    if not _has_gateway_credentials():
        raise HTTPException(
            status_code=503,
            detail="SSLCommerz validation credentials are not configured",
        )
    try:
        async with httpx.AsyncClient(timeout=10) as client:
            response = await client.get(
                f"{_gateway_base_url()}/validator/api/validationserverAPI.php",
                params={
                    "val_id": val_id,
                    "store_id": settings.SSLCOMMERZ_STORE_ID,
                    "store_passwd": settings.SSLCOMMERZ_STORE_PASSWD,
                    "format": "json",
                },
            )
        response.raise_for_status()
        validation = response.json()
    except (httpx.HTTPError, ValueError) as error:
        raise HTTPException(
            status_code=502,
            detail="SSLCommerz server-side validation could not be completed",
        ) from error

    try:
        valid_amount = Decimal(str(validation.get("amount")))
        expected_amount = Decimal(payment.amount)
    except (InvalidOperation, TypeError, ValueError) as error:
        raise HTTPException(status_code=400, detail="Invalid payment amount") from error
    if (
        validation.get("status") not in {"VALID", "VALIDATED"}
        or validation.get("tran_id") != payment.tran_id
        or validation.get("currency") != "BDT"
        or valid_amount != expected_amount
    ):
        raise HTTPException(status_code=400, detail="SSLCommerz validation did not match")
    return validation


async def _mark_target_payment(
    payment: PaymentTransaction,
    status: str,
    db: AsyncSession,
) -> None:
    model = Appointment if payment.target_type == "appointment" else MedicineOrder
    target = await db.scalar(
        select(model)
        .where(model.id == payment.target_id)
        .with_for_update()
    )
    if target is not None:
        target.payment_status = status
    payment.status = status


async def _complete_live_payment(
    payment: PaymentTransaction,
    val_id: str,
    db: AsyncSession,
) -> dict:
    if payment.status == "paid":
        return {"status": "paid", "transaction_id": payment.tran_id}
    validation = await _verify_gateway_payment(payment, val_id)
    payment.val_id = val_id
    await _mark_target_payment(payment, "paid", db)
    await db.commit()
    return {
        "status": "paid",
        "transaction_id": payment.tran_id,
        "provider_status": validation.get("status"),
    }


@router.post("/sslcommerz/validate")
async def validate_sslcommerz_payment(
    payload: PaymentValidateRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    payment = await db.scalar(
        select(PaymentTransaction)
        .where(
            PaymentTransaction.id == payload.payment_id,
            PaymentTransaction.user_id == current_user.id,
        )
        .with_for_update()
    )
    if payment is None:
        raise HTTPException(status_code=404, detail="Payment not found")
    result = await _complete_live_payment(payment, payload.val_id, db)
    return {
        **result,
        "notice": "Payment was validated by SSLCommerz.",
    }


@router.post("/sslcommerz/callback")
async def sslcommerz_callback(
    request: Request,
    result: str | None = Query(default=None),
    db: AsyncSession = Depends(get_db),
):
    body = (await request.body()).decode("utf-8", errors="replace")
    fields = {key: values[0] for key, values in parse_qs(body).items() if values}
    tran_id = fields.get("tran_id")
    if not tran_id:
        raise HTTPException(status_code=400, detail="Missing SSLCommerz transaction ID")
    payment = await db.scalar(
        select(PaymentTransaction)
        .where(PaymentTransaction.tran_id == tran_id)
        .with_for_update()
    )
    if payment is None:
        raise HTTPException(status_code=404, detail="Payment transaction not found")
    if payment.mode == "sandbox_simulation":
        raise HTTPException(
            status_code=400,
            detail="Use the authenticated sandbox simulation endpoint",
        )
    if payment.status == "paid":
        return {"status": "paid", "transaction_id": payment.tran_id}
    if result in {"fail", "cancel"}:
        if payment.status != "pending":
            # A late callback for a replaced attempt must not touch the order.
            return {"status": payment.status, "transaction_id": payment.tran_id}
        await _mark_target_payment(payment, "failed" if result == "fail" else "cancelled", db)
        await db.commit()
        return {"status": payment.status, "transaction_id": payment.tran_id}
    val_id = fields.get("val_id")
    if not val_id:
        raise HTTPException(status_code=400, detail="Missing SSLCommerz validation ID")
    return await _complete_live_payment(payment, val_id, db)


@router.post("/sslcommerz/sandbox-simulate")
async def simulate_sandbox_payment(
    payload: SandboxPaymentComplete,
    payment_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    payment = await db.scalar(
        select(PaymentTransaction)
        .where(
            PaymentTransaction.id == payment_id,
            PaymentTransaction.user_id == current_user.id,
        )
        .with_for_update()
    )
    if payment is None:
        raise HTTPException(status_code=404, detail="Payment not found")
    if payment.mode != "sandbox_simulation":
        raise HTTPException(
            status_code=409,
            detail="This payment is not using the built-in sandbox simulator",
        )
    if payment.status != "pending":
        raise HTTPException(status_code=409, detail="Payment is already completed")
    status = "paid" if payload.result == "success" else "failed"
    await _mark_target_payment(payment, status, db)
    await db.commit()
    return {
        "payment_id": str(payment.id),
        "transaction_id": payment.tran_id,
        "status": status,
        "notice": "Sandbox - demo, no real money.",
    }


@router.get("")
async def list_payments(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    result = await db.execute(
        select(PaymentTransaction)
        .where(PaymentTransaction.user_id == current_user.id)
        .order_by(PaymentTransaction.created_at.desc())
    )
    payments = result.scalars().all()
    return {
        "payments": [
            {
                **_payment_payload(payment, None),
                "created_at": (
                    payment.created_at.isoformat()
                    if payment.created_at
                    else None
                ),
            }
            for payment in payments
        ]
    }


@router.get("/{payment_id}")
async def get_payment_status(
    payment_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    payment = await db.scalar(
        select(PaymentTransaction).where(
            PaymentTransaction.id == payment_id,
            PaymentTransaction.user_id == current_user.id,
        )
    )
    if payment is None:
        raise HTTPException(status_code=404, detail="Payment not found")
    return _payment_payload(payment, None)
