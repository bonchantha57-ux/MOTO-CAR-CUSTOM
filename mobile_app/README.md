# MotoCar Custom — Flutter Mobile App (Android & iOS)

Customer Shop Mobile App connected directly to the live MotoCar Custom REST API:
- **Backend API:** `https://motocar-custom-api-jmzn.onrender.com/api`
- **Theme:** Midnight Slate + Royal Sapphire Blue (matching the Web App)

## Features
- **Home:** Hero showcase, horizontal category chips, live featured products grid, pull-to-refresh
- **Shop:** Live search, category filter, sort (Latest, Price Low → High, High → Low)
- **Product Detail:** High-res image, brand/category tags, rating, stock badge, quantity picker, Add to Cart & Buy Now
- **Cart & Checkout:** Persistent cart state, Bakong KHQR / Cash on Delivery checkout (`POST /api/v1/orders`)
- **Order Tracking:** Real-time tracking by order number (`GET /api/v1/orders/track/{orderNumber}`) with step timeline
- **Account:** Register, Login (Laravel Sanctum Bearer Token), My Orders history (`GET /api/v1/account/orders`)

## How to Run (First Time Setup)
Make sure [Flutter SDK](https://docs.flutter.dev/get-started/install/windows) is installed, then run:

```bash
cd mobile_app
flutter create . --platforms=android,ios
flutter pub get
flutter run
```

To build a release Android APK:
```bash
flutter build apk --release
```
