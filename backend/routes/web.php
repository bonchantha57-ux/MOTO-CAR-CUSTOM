<?php

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return view('welcome');
});

Route::get('/storage/{folder}/{filename}', function ($folder, $filename) {
    $safeFolder = basename((string) $folder);
    $safeFile = basename((string) $filename);
    $relativePath = "{$safeFolder}/{$safeFile}";
    $path = storage_path("app/public/{$relativePath}");

    if (file_exists($path)) {
        $publicFolder = public_path("storage/{$safeFolder}");
        if (!file_exists($publicFolder)) {
            @mkdir($publicFolder, 0755, true);
        }
        $publicFile = "{$publicFolder}/{$safeFile}";
        if (!file_exists($publicFile)) {
            @copy($path, $publicFile);
        }

        return response()->file($path, [
            'Cache-Control' => 'public, max-age=31536000',
        ]);
    }

    // Fallback to Neon PostgreSQL media_files table when ephemeral Render disk restarts
    $media = DB::table('media_files')->where('path', $relativePath)->first();
    if (!$media || empty($media->data_base64)) {
        abort(404);
    }

    $binary = base64_decode($media->data_base64, true);
    if ($binary === false) {
        abort(404);
    }

    // Rehydrate local cache on disk for faster subsequent reads
    foreach ([storage_path("app/public/{$safeFolder}"), public_path("storage/{$safeFolder}")] as $dir) {
        if (!file_exists($dir)) {
            @mkdir($dir, 0755, true);
        }
    }
    @file_put_contents($path, $binary);
    @file_put_contents(public_path("storage/{$relativePath}"), $binary);

    return response($binary, 200, [
        'Content-Type' => $media->mime_type ?: 'image/png',
        'Cache-Control' => 'public, max-age=31536000',
    ]);
})->where('filename', '.*');
