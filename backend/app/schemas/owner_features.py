from pydantic import BaseModel, Field


class FamilyMemberCreate(BaseModel):
    name: str = Field(min_length=1, max_length=255)
    relationship: str = Field(min_length=1, max_length=80)


class FamilyMemberResponse(BaseModel):
    id: str
    name: str
    relationship: str


class FamilyMembersResponse(BaseModel):
    data_label: str
    members: list[FamilyMemberResponse]


class DoctorSlotResponse(BaseModel):
    time: str
    available: bool


class DoctorSlotsResponse(BaseModel):
    doctor_id: str
    day: str
    slots: list[DoctorSlotResponse]
    data_label: str


class DoctorReviewResponse(BaseModel):
    rating: int
    comment: str | None
    created_at: str


class DoctorFeedbackResponse(BaseModel):
    average_rating: float | None
    count: int
    reviews: list[DoctorReviewResponse]
    data_label: str


class PharmacyOwnerBloodAccept(BaseModel):
    donor_name: str = Field(min_length=1, max_length=255)
    donor_phone: str = Field(min_length=1, max_length=30)


class PharmacyOwnerContact(BaseModel):
    name: str | None
    phone: str | None


class PharmacyOwnerPharmacy(BaseModel):
    id: str
    name: str


class PharmacyOwnerStats(BaseModel):
    views: int
    searches: int
    sos: int


class PharmacyOwnerStockItem(BaseModel):
    medicine_id: str
    name: str
    stock_status: str
    quantity: int
    price_per_unit: float | None


class PharmacyOwnerSosRequest(BaseModel):
    id: str
    message: str | None
    status: str
    created_at: str


class PharmacyOwnerIncomingBlood(BaseModel):
    id: str
    blood_group: str
    location: str
    urgency: str
    hospital: str | None
    units_needed: int


class PharmacyOwnerMockCommand(BaseModel):
    command: str | None
    reply: str | None
    label: str


class PharmacyOwnerDashboard(BaseModel):
    data_label: str
    pharmacy: PharmacyOwnerPharmacy
    owner_contact: PharmacyOwnerContact
    today: PharmacyOwnerStats
    inventory: list[PharmacyOwnerStockItem]
    incoming_sos: list[PharmacyOwnerSosRequest]
    incoming_blood: list[PharmacyOwnerIncomingBlood]
    last_mock_command: PharmacyOwnerMockCommand
