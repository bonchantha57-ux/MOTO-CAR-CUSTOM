<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Third Party Services
    |--------------------------------------------------------------------------
    |
    | This file is for storing the credentials for third party services such
    | as Resend, Postmark, AWS, and more. This file provides the de facto
    | location for this type of information, allowing packages to have
    | a conventional file to locate the various service credentials.
    |
    */

    'postmark' => [
        'key' => env('POSTMARK_API_KEY'),
    ],

    'resend' => [
        'key' => env('RESEND_API_KEY'),
    ],

    'ses' => [
        'key' => env('AWS_ACCESS_KEY_ID'),
        'secret' => env('AWS_SECRET_ACCESS_KEY'),
        'region' => env('AWS_DEFAULT_REGION', 'us-east-1'),
    ],

    'slack' => [
        'notifications' => [
            'bot_user_oauth_token' => env('SLACK_BOT_USER_OAUTH_TOKEN'),
            'channel' => env('SLACK_BOT_USER_DEFAULT_CHANNEL'),
        ],
    ],

    'abapay' => [
        'base_url' => env('ABAPAY_BASE_URL', 'https://abapay-auto-payment-u830.onrender.com/api/v1'),
        'api_key' => env('ABAPAY_API_KEY', 'apw_live_4c0f31b83336868dfd1ffe5f351071e51f959b26'),
        'currency' => strtoupper((string) env('ABAPAY_CURRENCY', 'KHR')),
        'usd_to_khr_rate' => (int) env('ABAPAY_USD_TO_KHR_RATE', 4100),
    ],

];
