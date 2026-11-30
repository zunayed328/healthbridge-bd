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


class NotificationUnreadCountResponse(BaseModel):
    unread_count: int


class NotificationReadAllResponse(BaseModel):
    read_count: int


class NotifyMeResponse(BaseModel):
    medicine_id: uuid.UUID
    is_active: bool
    already_subscribed: bool = False
    data_label: str = "Sample data"
