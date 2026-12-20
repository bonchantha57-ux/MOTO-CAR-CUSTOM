<?php

namespace Tests\Feature;

use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class PaymentKhqrTest extends TestCase
{
    use RefreshDatabase;
    public function test_generate_khqr_converts_usd_to_khr_and_uses_new_gateway(): void
    {
        Http::fake([
            'https://abapay-auto-payment-u830.onrender.com/api/v1/payments' => Http::response([
                'sessionId' => 'sess-123',
                'qrDataUrl' => 'data:image/png;base64,iVBORw0KGgo=',
                'eventsUrl' => 'https://abapay-auto-payment-u830.onrender.com/api/v1/payments/sess-123/events?api_key=test',
                'statusUrl' => 'https://abapay-auto-payment-u830.onrender.com/api/v1/payments/sess-123',
                'expireSeconds' => 180,
                'remainingSeconds' => 180,
                'currency' => 'KHR',
                'amount' => '738000',
                'tranId' => '179774267859480',
                'status' => 'pending',
            ], 201),
        ]);

        $res = $this->postJson('/api/v1/payment/khqr/generate', [
            'amount' => '180',
            'order_id' => 'MCC-TEST-1',
        ]);

        $res->assertStatus(200)
            ->assertJsonPath('status', 'success')
            ->assertJsonPath('sessionId', 'sess-123')
            ->assertJsonPath('currency', 'KHR')
            ->assertJsonPath('amount', '738000')
            ->assertJsonPath('expireSeconds', 180);

        Http::assertSent(function ($request) {
            return $request->url() === 'https://abapay-auto-payment-u830.onrender.com/api/v1/payments'
                && $request->hasHeader('X-API-Key', config('services.abapay.api_key'))
                && $request['amount'] === '738000'
                && $request['order_id'] === 'MCC-TEST-1';
        });
    }

    public function test_generate_khqr_preserves_sub_dollar_khr_amounts(): void
    {
        Http::fake([
            'https://abapay-auto-payment-u830.onrender.com/api/v1/payments' => Http::response([
                'sessionId' => 'sess-sub',
                'qrDataUrl' => 'data:image/png;base64,iVBORw0KGgo=',
                'eventsUrl' => 'https://abapay-auto-payment-u830.onrender.com/api/v1/payments/sess-sub/events?api_key=test',
                'statusUrl' => 'https://abapay-auto-payment-u830.onrender.com/api/v1/payments/sess-sub',
                'expireSeconds' => 180,
                'currency' => 'KHR',
                'amount' => '738',
                'status' => 'pending',
            ], 201),
        ]);

        $res = $this->postJson('/api/v1/payment/khqr/generate', [
            'amount' => '0.18',
            'order_id' => 'MCC-TEST-SUB',
        ]);

        $res->assertStatus(200)
            ->assertJsonPath('amount', '738');
    }

    public function test_check_khqr_status_hides_pending_tran_id_until_paid(): void
    {
        Http::fakeSequence()
            ->push([
                'sessionId' => 'sess-123',
                'status' => 'pending',
                'tranId' => '179774267859480',
            ], 200)
            ->push([
                'sessionId' => 'sess-123',
                'status' => 'paid',
                'tranId' => '179774267859480',
            ], 200);

        $pendingRes = $this->getJson('/api/v1/payment/khqr/status/sess-123');
        $pendingRes->assertStatus(200)
            ->assertJsonPath('paid', false)
            ->assertJsonPath('status', 'pending')
            ->assertJsonPath('tranId', null);

        $paidRes = $this->getJson('/api/v1/payment/khqr/status/sess-123');
        $paidRes->assertStatus(200)
            ->assertJsonPath('paid', true)
            ->assertJsonPath('status', 'paid')
            ->assertJsonPath('tranId', '179774267859480');
    }

    public function test_khqr_order_rejects_unpaid_sessions_and_accepts_verified_paid_sessions(): void
    {
        $this->seed(DatabaseSeeder::class);

        $orderPayload = [
            'items' => [
                [
                    'id' => 1,
                    'product_id' => 1,
                    'name' => 'Akrapovic Exhaust',
                    'sku' => 'MCC-EXH-001',
                    'price' => 0.1,
                    'quantity' => 1,
                ],
            ],
            'subtotal' => 0.1,
            'shipping_fee' => 0,
            'discount_amount' => 0.01,
            'total_amount' => 0.09,
            'payment_method' => 'khqr',
        ];

        // 1. Missing payment_session_id must be rejected with 422
        $this->postJson('/api/v1/orders', $orderPayload)
            ->assertStatus(422);
        $this->assertDatabaseCount('orders', 0);

        // 2. Unpaid (pending) session must be rejected with 422
        Http::fake([
            'https://abapay-auto-payment-u830.onrender.com/api/v1/payments/sess-unpaid' => Http::response([
                'sessionId' => 'sess-unpaid',
                'status' => 'pending',
                'tranId' => '179774267859480',
            ], 200),
            'https://abapay-auto-payment-u830.onrender.com/api/v1/payments/sess-paid' => Http::response([
                'sessionId' => 'sess-paid',
                'status' => 'paid',
                'tranId' => 'TXN-VERIFIED-999',
            ], 200),
        ]);

        $this->postJson('/api/v1/orders', array_merge($orderPayload, [
            'payment_session_id' => 'sess-unpaid',
        ]))->assertStatus(422);
        $this->assertDatabaseCount('orders', 0);

        // 3. Verified paid session creates order with verified tranId and stays idempotent
        $createRes = $this->postJson('/api/v1/orders', array_merge($orderPayload, [
            'payment_session_id' => 'sess-paid',
        ]));
        $createRes->assertStatus(201)
            ->assertJsonPath('data.payment_status', 'paid');

        $this->assertDatabaseHas('orders', [
            'payment_method' => 'khqr',
            'payment_status' => 'paid',
            'payment_reference' => 'TXN-VERIFIED-999',
        ]);

        // Duplicate call for same verified session does not create a second order
        $this->postJson('/api/v1/orders', array_merge($orderPayload, [
            'payment_session_id' => 'sess-paid',
        ]))->assertStatus(200);
        $this->assertDatabaseCount('orders', 1);
    }
}
