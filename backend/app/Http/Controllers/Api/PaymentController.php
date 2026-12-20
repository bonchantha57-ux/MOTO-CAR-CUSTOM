<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;

class PaymentController extends Controller
{
    /**
     * Resolve configured ABA PayWay Auto-Payment gateway settings.
     */
    private static function resolveConfig(): array
    {
        return [
            'base_url' => rtrim((string) config('services.abapay.base_url', 'https://abapay-auto-payment-u830.onrender.com/api/v1'), '/'),
            'api_key' => (string) config('services.abapay.api_key', 'apw_live_4c0f31b83336868dfd1ffe5f351071e51f959b26'),
            'currency' => strtoupper((string) config('services.abapay.currency', 'KHR')),
            'rate' => max(1, (int) config('services.abapay.usd_to_khr_rate', 4100)),
        ];
    }

    /**
     * Verify a real ABA PayWay / Bakong KHQR session directly against the gateway.
     */
    public static function verifySession(string $sessionId): array
    {
        $cfg = self::resolveConfig();

        try {
            $response = Http::timeout(20)
                ->withHeaders([
                    'Accept' => 'application/json',
                    'X-API-Key' => $cfg['api_key'],
                ])
                ->get("{$cfg['base_url']}/payments/{$sessionId}");

            $payload = $response->json();

            if (!$response->successful() || !is_array($payload)) {
                return [
                    'status' => 'pending',
                    'paid' => false,
                    'tranId' => null,
                    'sessionId' => $sessionId,
                    'message' => 'Waiting for payment confirmation...',
                    'raw' => $payload,
                ];
            }

            $paymentStatus = strtolower((string) ($payload['status'] ?? 'pending'));
            $isPaid = in_array($paymentStatus, ['paid', 'completed', 'success'], true);

            return [
                'status' => $paymentStatus,
                'paid' => $isPaid,
                'tranId' => $isPaid ? ($payload['tranId'] ?? ($payload['tran_id'] ?? null)) : null,
                'sessionId' => $sessionId,
                'raw' => $payload,
            ];
        } catch (\Exception $e) {
            return [
                'status' => 'pending',
                'paid' => false,
                'tranId' => null,
                'sessionId' => $sessionId,
                'message' => $e->getMessage(),
            ];
        }
    }

    /**
     * Create a real ABA PayWay / Bakong KHQR payment session via abapay-auto-payment
     */
    public function generateKhqr(Request $request)
    {
        $cfg = self::resolveConfig();
        $rawAmount = floatval($request->input('amount', '1'));
        $orderId = (string) $request->input('order_id', 'MCC-' . time());
        $inputCurrency = strtoupper((string) $request->input('currency', 'USD'));

        // Store catalog & cart prices are in USD; convert to KHR when the PayWay link operates in KHR
        if ($cfg['currency'] === 'KHR') {
            $chargeAmount = $inputCurrency === 'KHR'
                ? max(100, (int) round($rawAmount))
                : max(100, (int) round($rawAmount * $cfg['rate']));
            $amountString = (string) $chargeAmount;
        } else {
            $amountString = (string) max(1, round($rawAmount, 2));
        }

        try {
            $response = Http::timeout(25)
                ->withHeaders([
                    'Content-Type' => 'application/json',
                    'Accept' => 'application/json',
                    'X-API-Key' => $cfg['api_key'],
                ])
                ->post("{$cfg['base_url']}/payments", [
                    'amount' => $amountString,
                    'order_id' => $orderId,
                ]);

            $payload = $response->json();

            if (!$response->successful() || !is_array($payload)) {
                $errMessage = is_array($payload)
                    ? ($payload['message'] ?? ($payload['error'] ?? 'Unable to generate ABA KHQR payment session.'))
                    : 'Unable to generate ABA KHQR payment session.';

                return response()->json([
                    'status' => 'error',
                    'message' => $errMessage,
                    'http_status' => $response->status(),
                ], 502);
            }

            return response()->json([
                'status' => 'success',
                'sessionId' => $payload['sessionId'] ?? ($payload['session_id'] ?? null),
                'qrDataUrl' => $payload['qrDataUrl'] ?? ($payload['qr_data_url'] ?? null),
                'eventsUrl' => $payload['eventsUrl'] ?? ($payload['events_url'] ?? null),
                'statusUrl' => $payload['statusUrl'] ?? ($payload['status_url'] ?? null),
                'expireSeconds' => $payload['expireSeconds'] ?? null,
                'remainingSeconds' => $payload['remainingSeconds'] ?? null,
                'currency' => $payload['currency'] ?? $cfg['currency'],
                'amount' => (string) ($payload['amount'] ?? $amountString),
                'usd_amount' => (string) $rawAmount,
                'order_id' => $orderId,
                'linkUrl' => $payload['linkUrl'] ?? null,
                'abaDeepLink' => $payload['abaDeepLink'] ?? null,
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
        return response()->json(self::verifySession($sessionId));
    }
}
