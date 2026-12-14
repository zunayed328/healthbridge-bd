import uuid
from typing import Literal

from pydantic import BaseModel


class PaymentInitRequest(BaseModel):
    target_type: Literal["appointment", "order"]
    target_id: uuid.UUID


class SandboxPaymentComplete(BaseModel):
    result: Literal["success", "fail"]


class PaymentValidateRequest(BaseModel):
    payment_id: uuid.UUID
    val_id: str
