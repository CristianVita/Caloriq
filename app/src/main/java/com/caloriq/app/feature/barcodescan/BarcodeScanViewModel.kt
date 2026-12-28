package com.caloriq.app.feature.barcodescan

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.caloriq.app.core.data.repository.FoodCatalogRepository
import com.caloriq.app.core.model.Barcodes
import com.caloriq.app.core.model.FoodLookupException
import com.caloriq.app.core.ui.LookupFailure
import com.caloriq.app.core.ui.toFailure
import com.caloriq.app.di.caloriqApplication
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

sealed interface ScanState {
    data object Scanning : ScanState

    data class LookingUp(val barcode: String) : ScanState

    /** The entry form can be opened: a saved food ([foodId]) or an online product ([barcode]). */
    data class Found(val foodId: Long?, val barcode: String?) : ScanState

    /** Neither saved nor online, or the lookup failed ([failure]). */
    data class Unresolved(val barcode: String, val failure: LookupFailure) : ScanState
}

class BarcodeScanViewModel(private val catalog: FoodCatalogRepository) : ViewModel() {

    private val _state = MutableStateFlow<ScanState>(ScanState.Scanning)
    val state: StateFlow<ScanState> = _state.asStateFlow()

    /**
     * A code seen by the camera. Ignored unless the scanner is waiting for one,
     * so the same package in front of the lens is looked up only once; invalid
     * codes are ignored and scanning goes on.
     */
    fun onDetected(raw: String, isUpcE: Boolean) {
        if (_state.value != ScanState.Scanning) return
        lookUp(Barcodes.canonical(raw, isUpcE) ?: return)
    }

    fun retry() {
        (_state.value as? ScanState.Unresolved)?.let { lookUp(it.barcode) }
    }

    fun scanAgain() {
        _state.value = ScanState.Scanning
    }

    /** Saved foods first (works offline), then Open Food Facts. */
    private fun lookUp(barcode: String) {
        _state.value = ScanState.LookingUp(barcode)
        viewModelScope.launch {
            _state.value = try {
                val saved = catalog.getFoodByBarcode(barcode)
                when {
                    saved != null -> ScanState.Found(foodId = saved.id, barcode = null)
                    catalog.findOnline(barcode) != null -> ScanState.Found(foodId = null, barcode = barcode)
                    else -> ScanState.Unresolved(barcode, LookupFailure.NOT_FOUND)
                }
            } catch (e: FoodLookupException) {
                ScanState.Unresolved(barcode, e.toFailure())
            }
        }
    }

    companion object {
        fun factory(): ViewModelProvider.Factory = viewModelFactory {
            initializer { BarcodeScanViewModel(caloriqApplication().container.foodCatalogRepository) }
        }
    }
}
