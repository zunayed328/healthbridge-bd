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
    orders: int
    sos: int


class PharmacyOwnerProfileUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=255)
    address: str | None = None
    area: str | None = Field(default=None, max_length=100)
    city: str | None = Field(default=None, min_length=1, max_length=100)
    phone: str | None = Field(default=None, max_length=20)
    opening_hours: str | None = Field(default=None, max_length=255)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)


class PharmacyOwnerProfile(BaseModel):
    id: str
    name: str
    address: str | None
    area: str | None
    city: str
    phone: str | None
    opening_hours: str | None
    latitude: float | None
    longitude: float | None


class PharmacyOwnerCatalogMedicine(BaseModel):
    id: str
    brand_name: str
    generic_name: str
    manufacturer: str | None
    strength: str | None
    dosage_form: str | None
    mrp: float | None
    requires_prescription: bool


class PharmacyOwnerCatalogResponse(BaseModel):
    data_label: str
    medicines: list[PharmacyOwnerCatalogMedicine]


class PharmacyOwnerInventoryUpdate(BaseModel):
    stock_status: str = Field(pattern="^(in_stock|low_stock|out_of_stock|unknown)$")
    quantity: int = Field(ge=0)
    price_per_unit: float | None = Field(default=None, ge=0)
    notes: str | None = None
    update_source: str = Field(default="manual", max_length=50)


class PharmacyOwnerInventoryItem(BaseModel):
    inventory_id: str
    medicine_id: str
    brand_name: str
    generic_name: str
    strength: str | None
    dosage_form: str | None
    stock_status: str
    quantity: int
    price_per_unit: float | None
    last_updated: str


class PharmacyOwnerInventoryList(BaseModel):
    pharmacy_id: str
    pharmacy_name: str
    inventory: list[PharmacyOwnerInventoryItem]


class PharmacyOwnerOrder(BaseModel):
    id: str
    patient_id: str
    items: list[dict]
    total: int
    status: str
    payment_status: str
    payment_method: str = "sslcommerz"
    delivery_method: str = "delivery"
    delivery_address: str | None = None
    notice: str
    created_at: str | None


class PharmacyOwnerOrdersResponse(BaseModel):
    data_label: str
    orders: list[PharmacyOwnerOrder]


class PharmacyOwnerDailyAnalytics(BaseModel):
    day: str
    views: int
    searches: int
    orders: int
    data_label: str


class PharmacyOwnerOrderStatusUpdate(BaseModel):
    status: str = Field(pattern="^(accepted|ready|delivered|rejected)$")
    reason: str | None = Field(default=None, max_length=255)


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
    distance_km: float | None = None
    requester_name: str | None = None
    requester_phone: str | None = None
    responder_name: str | None = None
    latitude: float | None = None
    longitude: float | None = None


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
    accepted_sos: list[PharmacyOwnerSosRequest] = []
    incoming_blood: list[PharmacyOwnerIncomingBlood]
    last_mock_command: PharmacyOwnerMockCommand
