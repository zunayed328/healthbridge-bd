from pydantic import BaseModel, ConfigDict, Field


class MockWhatsAppRequest(BaseModel):
    from_: str = Field(alias="from")
    text: str = Field(max_length=200)

    model_config = ConfigDict(populate_by_name=True)


class MockWhatsAppReply(BaseModel):
    reply: str
