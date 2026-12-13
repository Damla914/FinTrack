import random
from faker import Faker
from datetime import datetime, timedelta, date, time
from data_list import TURKISH_CITIES, FIRST_NAMES, LAST_NAMES

fake = Faker('tr_TR')

# Kategori değerleri tek yerde tanımlanır; SQL sorguları da bu değerleri kullanır.
# Ağırlıklar (weights) gerçekçi dağılım sağlar: her kategori eşit olasılıkla seçilmez.
CUSTOMER_STATUSES = (["active", "inactive"], [85, 15])
ACCOUNT_TYPES = (["checking", "savings", "investment"], [55, 35, 10])
ACCOUNT_STATUSES = (["active", "inactive"], [90, 10])
TRANSACTION_TYPES = (["income", "expense", "transfer"], [25, 60, 15])
TRANSACTION_CHANNELS = (["atm", "branch", "pos", "mobile", "web"], [10, 5, 30, 40, 15])
TRANSACTION_STATUSES = (["successful", "pending", "failed"], [90, 3, 7])
MERCHANT_CATEGORIES = (
    ["food", "shopping", "transportation", "health",
     "entertainment", "education", "utilities"],
    [30, 25, 15, 8, 10, 4, 8]
)
LOAN_TYPES = (["personal", "housing", "vehicle", "education"], [50, 15, 25, 10])
LOAN_DURATIONS_DAYS = [365, 730, 1095, 1825]

# İşlem tipine göre tutar aralığı (TRY)
TRANSACTION_AMOUNT_RANGES = {
    "income": (1000, 50000),
    "expense": (10, 5000),
    "transfer": (100, 20000),
}

# Kredi tipine göre tutar aralığı (TRY)
LOAN_AMOUNT_RANGES = {
    "personal": (5000, 150000),
    "housing": (500000, 5000000),
    "vehicle": (200000, 1500000),
    "education": (10000, 100000),
}


def weighted_choice(options):
    values, weights = options
    return random.choices(values, weights=weights, k=1)[0]


def generate_customer_data():
    registration_date = fake.date_between(start_date='-5y', end_date='today')

    # Müşteri kayıt olduğu tarihte en az 18, en fazla 75 yaşında olmalı.
    birth_date = fake.date_between(
        start_date=registration_date - timedelta(days=75 * 365),
        end_date=registration_date - timedelta(days=18 * 365)
    )

    customer = {
        "first_name": random.choice(FIRST_NAMES),
        "last_name": random.choice(LAST_NAMES),
        "birth_date": birth_date,
        "city": random.choice(TURKISH_CITIES),
        # Gelir dağılımı sağa çarpık: çoğu müşteri düşük-orta gelirli.
        "monthly_income": round(random.triangular(15000, 150000, 30000), 2),
        "registration_date": registration_date,
        "status": weighted_choice(CUSTOMER_STATUSES)
    }
    return customer


def generate_account_data(customer_id, registration_date):
    account = {
        "customer_id": customer_id,
        "account_type": weighted_choice(ACCOUNT_TYPES),
        "balance": round(random.uniform(0, 100000), 2),
        "currency": "TRY",
        "open_date": fake.date_between(start_date=registration_date, end_date='today'),
        "status": weighted_choice(ACCOUNT_STATUSES)
    }
    return account


def generate_transaction_data(account_id, account_open_date):
    transaction_start = datetime.combine(account_open_date, time.min)
    transaction_type = weighted_choice(TRANSACTION_TYPES)
    min_amount, max_amount = TRANSACTION_AMOUNT_RANGES[transaction_type]

    # Harcama kategorisi yalnızca harcama (expense) işlemlerinde anlamlıdır.
    if transaction_type == "expense":
        merchant_category = weighted_choice(MERCHANT_CATEGORIES)
    else:
        merchant_category = None

    transaction = {
        "account_id": account_id,
        "transaction_type": transaction_type,
        "amount": round(random.uniform(min_amount, max_amount), 2),
        "transaction_date": fake.date_time_between(
            start_date=transaction_start,
            end_date='now'
        ),
        "channel": weighted_choice(TRANSACTION_CHANNELS),
        "status": weighted_choice(TRANSACTION_STATUSES),
        "merchant_category": merchant_category
    }
    return transaction


def generate_loan_data(customer_id, registration_date):
    loan_type = weighted_choice(LOAN_TYPES)
    min_amount, max_amount = LOAN_AMOUNT_RANGES[loan_type]
    loan_duration = random.choice(LOAN_DURATIONS_DAYS)

    # Kredi, müşteri kayıt olduktan sonra açılabilir.
    start_date = fake.date_between(start_date=registration_date, end_date='today')
    due_date = start_date + timedelta(days=loan_duration)

    # Durum tarihlerle tutarlı olmalı: vadesi geçmiş kredi "active" olamaz.
    if due_date < date.today():
        status = random.choices(["closed", "defaulted"], weights=[85, 15], k=1)[0]
    else:
        status = random.choices(["active", "defaulted"], weights=[92, 8], k=1)[0]

    loan = {
        "customer_id": customer_id,
        "loan_type": loan_type,
        "loan_amount": round(random.uniform(min_amount, max_amount), 2),
        "interest_rate": round(random.uniform(5, 20), 2),
        "start_date": start_date,
        "due_date": due_date,
        "status": status
    }
    return loan


def generate_payment_data(loan_id, loan_start_date, loan_due_date,
                          loan_amount, loan_status, remaining_amount):
    """Bir kredi için tek bir ödeme üretir.

    remaining_amount: kredinin henüz ödenmemiş tutarı. Toplam ödeme kredi
    tutarını aşmasın diye taksit bu tutarla sınırlanır. Ödenecek tutar
    kalmadıysa None döner.
    """
    # 1 TL'den az borç kaldıysa kredi ödenmiş sayılır (0,00 TL'lik ödeme üretilmez).
    if remaining_amount < 1:
        return None

    payment_end_date = min(loan_due_date, date.today())
    payment_date = fake.date_between(start_date=loan_start_date, end_date=payment_end_date)

    # Aylık taksit ≈ kredi tutarı / vade (ay), ±%10 oynama ile.
    months = max((loan_due_date - loan_start_date).days // 30, 1)
    installment = float(loan_amount) / months * random.uniform(0.9, 1.1)
    amount = round(min(installment, remaining_amount), 2)

    # Temerrüde düşmüş kredilerde başarısız ödeme oranı yüksektir.
    if loan_status == "defaulted":
        status_weights = [50, 10, 40]
    else:
        status_weights = [92, 3, 5]
    payment_status = random.choices(
        ["completed", "pending", "failed"], weights=status_weights, k=1
    )[0]

    # "pending" yalnızca son 30 gündeki ödemeler için anlamlıdır.
    if payment_status == "pending" and payment_date < date.today() - timedelta(days=30):
        payment_status = "completed"

    payment = {
        "loan_id": loan_id,
        "amount": amount,
        "payment_date": payment_date,
        "payment_status": payment_status
    }
    return payment
