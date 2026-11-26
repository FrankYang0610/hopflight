package com.hopflight.app.planner

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch

sealed interface SearchState {
    data object Idle : SearchState
    data object Searching : SearchState
    data class Failed(val message: String) : SearchState
    data class Results(val items: List<Itinerary>) : SearchState
}

class PlannerViewModel : ViewModel() {
    var query by mutableStateOf(FlightQuery())
        private set
    var state by mutableStateOf<SearchState>(SearchState.Idle)
        private set
    var selected by mutableStateOf(0)
        private set
    private var request: Job? = null

    fun edit(value: FlightQuery) {
        request?.cancel()
        query = value
        state = SearchState.Idle
        selected = 0
    }
    fun select(index: Int) { selected = index }
    fun search() {
        if (!query.ready || state == SearchState.Searching) return
        state = SearchState.Searching
        request = viewModelScope.launch {
            state = try {
                SearchState.Results(PlannerApi.search(query))
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                SearchState.Failed(e.localizedMessage ?: "Could not load flights.")
            }
        }
    }
}
