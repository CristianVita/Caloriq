package com.caloriq.app.core.model

/**
 * Where a food or log entry came from. Stored as text, so later sources
 * (external databases, barcode, label scan, AI) can be added without a
 * schema migration.
 */
enum class FoodSource { MANUAL }
