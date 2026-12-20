<?php

namespace Tests\Feature;

use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class PaymentKhqrTest extends TestCase
{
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
}
