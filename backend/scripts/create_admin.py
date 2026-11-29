import asyncio
import getpass
import os

from sqlalchemy import select

from app.core.database import AsyncSessionLocal
from app.core.security import get_password_hash
from app.models.user import Role, User


async def create_or_promote_admin() -> None:
    email = os.getenv("ADMIN_EMAIL") or input("Admin email: ").strip()
    if not email:
        raise ValueError("Admin email is required")

    async with AsyncSessionLocal() as db:
        user = await db.scalar(select(User).where(User.email == email))
        admin_role = await db.scalar(select(Role).where(Role.name == "admin"))
        if admin_role is None:
            raise RuntimeError("Admin role does not exist; run the role seeder first")

        if user is not None:
            user.role_id = admin_role.id
            await db.commit()
            print("Existing user promoted to admin.")
            return

        password = getpass.getpass("Admin password: ")
        if len(password) < 12:
            raise ValueError("Admin password must be at least 12 characters")

        db.add(
            User(
                email=email,
                password_hash=get_password_hash(password),
                is_active=True,
                is_verified=False,
                role_id=admin_role.id,
            )
        )
        await db.commit()
        print("Admin user created.")


if __name__ == "__main__":
    asyncio.run(create_or_promote_admin())
