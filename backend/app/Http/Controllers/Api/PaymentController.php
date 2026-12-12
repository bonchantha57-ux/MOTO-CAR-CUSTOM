<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;

class PaymentController extends Controller
{
    /**
     * Create a real ABA PayWay / Bakong KHQR payment session via abapay-auto-payment
     */
    public function generateKhqr(Request $request)
    {
        $amount = $request->input('amount', '1');
        $orderId = $request->input('order_id', 'MCC-' . time());

        $baseUrl = rtrim(config('services.abapay.base_url', 'https://abapay-auto-payment.onrender.com/api/v1'), '/');
        $apiKey = config('services.abapay.api_key', 'apw_live_48bdac5addc5d543c23a45c3e3a468c79be9d649');

        try {
            $response = Http::timeout(25)
                ->withHeaders([
                    'Content-Type' => 'application/json',
                    'Accept' => 'application/json',
                    'X-API-Key' => $apiKey,
                ])
                ->post("{$baseUrl}/payments", [
                    'amount' => (string) $amount,
                    'order_id' => (string) $orderId,
                ]);

            $payload = $response->json();

            if (!$response->successful() || !is_array($payload)) {
                return response()->json([
                    'status' => 'error',
                    'message' => is_array($payload) && isset($payload['message'])
                        ? $payload['message']
                        : 'Unable to generate ABA KHQR payment session.',
                    'http_status' => $response->status(),
                ], 502);
            }

            return response()->json([
                'status' => 'success',
                'sessionId' => $payload['sessionId'] ?? ($payload['session_id'] ?? null),
                'qrDataUrl' => $payload['qrDataUrl'] ?? ($payload['qr_data_url'] ?? null),
                'eventsUrl' => $payload['eventsUrl'] ?? ($payload['events_url'] ?? null),
                'statusUrl' => $payload['statusUrl'] ?? ($payload['status_url'] ?? null),
                'amount' => (string) $amount,
                'order_id' => (string) $orderId,
                'raw' => $payload,
            ]);
        } catch (\Exception $e) {
            return response()->json([
                'status' => 'error',
                'message' => 'Payment gateway connection error: ' . $e->getMessage(),
            ], 500);
        }
    }

    /**
     * Poll real-time payment verification status by sessionId
     */
    public function checkKhqrStatus(string $sessionId)
    {
        $baseUrl = rtrim(config('services.abapay.base_url', 'https://abapay-auto-payment.onrender.com/api/v1'), '/');
        $apiKey = config('services.abapay.api_key', 'apw_live_48bdac5addc5d543c23a45c3e3a468c79be9d649');

        try {
            $response = Http::timeout(20)
                ->withHeaders([
                    'Accept' => 'application/json',
                    'X-API-Key' => $apiKey,
                ])
                ->get("{$baseUrl}/payments/{$sessionId}");

            $payload = $response->json();

            if (!$response->successful() || !is_array($payload)) {
                return response()->json([
                    'status' => 'pending',
                    'paid' => false,
                    'message' => 'Waiting for payment confirmation...',
                ]);
            }

            $paymentStatus = strtolower((string) ($payload['status'] ?? 'pending'));
            $isPaid = in_array($paymentStatus, ['paid', 'completed', 'success'], true);

            return response()->json([
                'status' => $paymentStatus,
                'paid' => $isPaid,
                'tranId' => $payload['tranId'] ?? ($payload['tran_id'] ?? null),
                'sessionId' => $sessionId,
                'raw' => $payload,
            ]);
        } catch (\Exception $e) {
            return response()->json([
                'status' => 'pending',
                'paid' => false,
                'message' => $e->getMessage(),
            ]);
        }
    }
}
