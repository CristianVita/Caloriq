package com.caloriq.app.core.model

/**
 * Where a food or log entry came from. Stored as text, so later sources
 * (label scan, AI) can be added without a schema migration.
 */
enum class FoodSource { MANUAL, OPEN_FOOD_FACTS, USDA, AI_ESTIMATE }
