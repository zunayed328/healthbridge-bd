import uuid

from pydantic import BaseModel


class NotificationResponse(BaseModel):
    id: uuid.UUID
    title: str
    message: str
    category: str
    time_label: str
    is_read: bool


class NotificationReadResponse(BaseModel):
    id: uuid.UUID
    is_read: bool
