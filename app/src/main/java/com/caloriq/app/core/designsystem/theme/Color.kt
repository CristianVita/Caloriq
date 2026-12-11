package com.caloriq.app.core.designsystem.theme

import androidx.compose.ui.graphics.Color

// Brand palette. Emerald is the single accent; everything else is a
// green-tinted neutral so surfaces feel cohesive without competing with it.

internal object Emerald {
    val E50 = Color(0xFFECFDF5)
    val E100 = Color(0xFFD1FAE5)
    val E200 = Color(0xFFA7F3D0)
    val E300 = Color(0xFF6EE7B7)
    val E400 = Color(0xFF34D399)
    val E500 = Color(0xFF10B981)
    val E600 = Color(0xFF059669)
    val E700 = Color(0xFF047857)
    val E800 = Color(0xFF065F46)
    val E900 = Color(0xFF064E3B)
    val E950 = Color(0xFF022C22)
}

// Light scheme
internal val LightPrimary = Emerald.E700
internal val LightOnPrimary = Color.White
internal val LightPrimaryContainer = Emerald.E100
internal val LightOnPrimaryContainer = Emerald.E950
internal val LightSecondary = Color(0xFF4B635A)
internal val LightOnSecondary = Color.White
internal val LightSecondaryContainer = Color(0xFFCEE9DC)
internal val LightOnSecondaryContainer = Color(0xFF082018)
internal val LightTertiary = Color(0xFF3E6374)
internal val LightOnTertiary = Color.White
internal val LightTertiaryContainer = Color(0xFFC2E8FC)
internal val LightOnTertiaryContainer = Color(0xFF001F2A)
internal val LightError = Color(0xFFBA1A1A)
internal val LightOnError = Color.White
internal val LightErrorContainer = Color(0xFFFFDAD6)
internal val LightOnErrorContainer = Color(0xFF410002)
internal val LightBackground = Color(0xFFF6FBF8)
internal val LightOnBackground = Color(0xFF151D1A)
internal val LightSurface = Color(0xFFF6FBF8)
internal val LightOnSurface = Color(0xFF151D1A)
internal val LightSurfaceVariant = Color(0xFFDBE5DF)
internal val LightOnSurfaceVariant = Color(0xFF404944)
internal val LightOutline = Color(0xFF707974)
internal val LightOutlineVariant = Color(0xFFBFC9C3)
internal val LightSurfaceDim = Color(0xFFD6DBD8)
internal val LightSurfaceBright = Color(0xFFF6FBF8)
internal val LightSurfaceContainerLowest = Color(0xFFFFFFFF)
internal val LightSurfaceContainerLow = Color(0xFFF0F5F2)
internal val LightSurfaceContainer = Color(0xFFEAEFEC)
internal val LightSurfaceContainerHigh = Color(0xFFE4EAE6)
internal val LightSurfaceContainerHighest = Color(0xFFDFE4E1)
internal val LightInverseSurface = Color(0xFF2A322F)
internal val LightInverseOnSurface = Color(0xFFEDF2EF)
internal val LightInversePrimary = Emerald.E300

// Dark scheme
internal val DarkPrimary = Emerald.E400
internal val DarkOnPrimary = Emerald.E950
internal val DarkPrimaryContainer = Emerald.E800
internal val DarkOnPrimaryContainer = Emerald.E100
internal val DarkSecondary = Color(0xFFB2CCC0)
internal val DarkOnSecondary = Color(0xFF1E352C)
internal val DarkSecondaryContainer = Color(0xFF344C42)
internal val DarkOnSecondaryContainer = Color(0xFFCEE9DC)
internal val DarkTertiary = Color(0xFFA6CCDF)
internal val DarkOnTertiary = Color(0xFF083544)
internal val DarkTertiaryContainer = Color(0xFF254B5B)
internal val DarkOnTertiaryContainer = Color(0xFFC2E8FC)
internal val DarkError = Color(0xFFFFB4AB)
internal val DarkOnError = Color(0xFF690005)
internal val DarkErrorContainer = Color(0xFF93000A)
internal val DarkOnErrorContainer = Color(0xFFFFDAD6)
internal val DarkBackground = Color(0xFF0B1210)
internal val DarkOnBackground = Color(0xFFDEE4E0)
internal val DarkSurface = Color(0xFF0B1210)
internal val DarkOnSurface = Color(0xFFDEE4E0)
internal val DarkSurfaceVariant = Color(0xFF404944)
internal val DarkOnSurfaceVariant = Color(0xFFBFC9C3)
internal val DarkOutline = Color(0xFF89938E)
internal val DarkOutlineVariant = Color(0xFF404944)
internal val DarkSurfaceDim = Color(0xFF0B1210)
internal val DarkSurfaceBright = Color(0xFF313936)
internal val DarkSurfaceContainerLowest = Color(0xFF060D0B)
internal val DarkSurfaceContainerLow = Color(0xFF131B18)
internal val DarkSurfaceContainer = Color(0xFF17201C)
internal val DarkSurfaceContainerHigh = Color(0xFF212A27)
internal val DarkSurfaceContainerHighest = Color(0xFF2C3531)
internal val DarkInverseSurface = Color(0xFFDEE4E0)
internal val DarkInverseOnSurface = Color(0xFF2A322F)
internal val DarkInversePrimary = Emerald.E700
