<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Store uploaded media binaries (base64) in PostgreSQL so Render Free container
     * restarts never lose uploaded product or avatar images.
     */
    public function up(): void
    {
        if (!Schema::hasTable('media_files')) {
            Schema::create('media_files', function (Blueprint $table) {
                $table->id();
                $table->string('folder', 60)->default('products');
                $table->string('filename');
                $table->string('path', 500)->unique();
                $table->string('mime_type', 120)->default('image/png');
                $table->integer('size')->default(0);
                $table->longText('data_base64');
                $table->timestamps();
            });
        }
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('media_files');
    }
};
