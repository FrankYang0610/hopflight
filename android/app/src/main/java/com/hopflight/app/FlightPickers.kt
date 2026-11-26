package com.hopflight.app

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import com.hopflight.app.planner.Airport
import com.hopflight.app.ui.theme.*
import java.util.Locale
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.delay

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AirportPicker(title: String, close: () -> Unit, suggestions: suspend (String) -> List<Airport>, choose: (Airport) -> Unit) {
    var text by rememberSaveable { mutableStateOf("") }
    val term = text.trim()
    var matches by remember(term) { mutableStateOf(emptyList<Airport>()) }
    var status by remember(term) { mutableStateOf(if (term.length >= 2) "Searching airports…" else "") }
    var finished by remember(term) { mutableStateOf(false) }
    val typed = if (term.matches(Regex("[a-zA-Z]{3}"))) term.uppercase(Locale.ROOT) else term
    val exact = matches.firstOrNull { it.code.equals(typed, ignoreCase = true) }
    fun submit() { if (finished) choose(exact ?: Airport(typed)) }
    LaunchedEffect(term) {
        if (term.length < 2) return@LaunchedEffect
        delay(350)
        try {
            matches = suggestions(term)
            status = if (matches.isEmpty()) "No matching airports." else ""
        } catch (e: CancellationException) { throw e }
        catch (e: Exception) { status = "Airport suggestions unavailable. You can enter an airport code or city." }
        finished = true
    }
    ModalBottomSheet(onDismissRequest = close, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = Paper) {
        Column(Modifier.fillMaxWidth().fillMaxHeight(.84f).imePadding().padding(horizontal = 20.dp)) {
            Text(title, style = MaterialTheme.typography.headlineMedium, color = Ink, fontWeight = FontWeight.Bold)
            Spacer(Modifier.height(14.dp))
            OutlinedTextField(value = text, onValueChange = { text = it.take(100) }, singleLine = true,
                label = { Text("City or airport code") }, leadingIcon = { Glyph(FlightIcon.Search) },
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done), keyboardActions = KeyboardActions(onDone = { submit() }),
                shape = panelShape, modifier = Modifier.fillMaxWidth())
            if (status.isNotEmpty()) Text(status, color = Muted, modifier = Modifier.padding(vertical = 10.dp))
            LazyColumn {
                items(matches, key = { it.code }) { airport ->
                    ListItem(headlineContent = { Text(airport.name.ifBlank { airport.code }) },
                        supportingContent = { if (airport.city.isNotBlank()) Text(airport.city) },
                        trailingContent = { Text(airport.code, color = Blue, fontWeight = FontWeight.Bold) },
                        modifier = Modifier.clickable { choose(airport) })
                }
                if (finished && exact == null) item {
                    TextButton(onClick = ::submit) { Text("Use “$typed”") }
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ChoiceSheet(title: String, choices: List<String>, selected: Int, close: () -> Unit, choose: (Int) -> Unit) {
    ModalBottomSheet(onDismissRequest = close, containerColor = Paper) {
        Text(title, style = MaterialTheme.typography.headlineSmall, color = Ink, fontWeight = FontWeight.Bold,
            modifier = Modifier.padding(horizontal = 20.dp, vertical = 8.dp))
        LazyColumn(modifier = Modifier.navigationBarsPadding()) {
            itemsIndexed(choices) { i, choice ->
                Row(Modifier.fillMaxWidth().clickable { choose(i) }.heightIn(min = 48.dp).padding(horizontal = 24.dp),
                    verticalAlignment = Alignment.CenterVertically) {
                    Text(choice, color = Ink, modifier = Modifier.weight(1f))
                    if (i == selected) Glyph(FlightIcon.Check)
                }
            }
        }
    }
}
