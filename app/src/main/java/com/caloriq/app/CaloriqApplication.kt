package com.caloriq.app

import android.app.Application
import com.caloriq.app.di.AppContainer
import com.caloriq.app.di.DefaultAppContainer

class CaloriqApplication : Application() {
    lateinit var container: AppContainer
        private set

    override fun onCreate() {
        super.onCreate()
        container = DefaultAppContainer(this)
    }
}
