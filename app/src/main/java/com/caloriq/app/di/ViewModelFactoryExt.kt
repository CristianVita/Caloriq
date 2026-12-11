package com.caloriq.app.di

import androidx.lifecycle.ViewModelProvider.AndroidViewModelFactory.Companion.APPLICATION_KEY
import androidx.lifecycle.viewmodel.CreationExtras
import com.caloriq.app.CaloriqApplication

/** Access the [CaloriqApplication] (and its container) inside a ViewModel factory. */
fun CreationExtras.caloriqApplication(): CaloriqApplication =
    checkNotNull(this[APPLICATION_KEY]) as CaloriqApplication
