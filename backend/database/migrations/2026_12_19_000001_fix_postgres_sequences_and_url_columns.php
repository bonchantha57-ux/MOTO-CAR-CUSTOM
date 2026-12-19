<?php

use App\Support\DatabaseHelper;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Widen media URL columns so long image URLs do not truncate on PostgreSQL,
     * and resync PostgreSQL auto-increment sequences after explicit-ID seeding.
     */
    public function up(): void
    {
        Schema::table('products', function (Blueprint $table) {
            $table->text('thumbnail')->nullable()->change();
        });

        Schema::table('product_images', function (Blueprint $table) {
            $table->text('url')->change();
        });

        Schema::table('users', function (Blueprint $table) {
            $table->text('avatar')->nullable()->change();
        });

        DatabaseHelper::syncAllSequences();
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('products', function (Blueprint $table) {
            $table->string('thumbnail')->nullable()->change();
        });

        Schema::table('product_images', function (Blueprint $table) {
            $table->string('url')->change();
        });

        Schema::table('users', function (Blueprint $table) {
            $table->string('avatar')->nullable()->change();
        });
    }
};
