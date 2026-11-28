package com.clipsync.android.ui

import android.widget.Toast
import androidx.activity.compose.BackHandler
import androidx.compose.animation.animateContentSize
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.outlined.DeleteOutline
import androidx.compose.material.icons.outlined.ExpandLess
import androidx.compose.material.icons.outlined.ExpandMore
import androidx.compose.material.icons.outlined.History
import androidx.compose.material.icons.outlined.PushPin
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.ArrowDropDown
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.DateRange
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.clipsync.android.history.ClipboardHistory
import com.clipsync.android.history.HistoryDatePreset
import com.clipsync.android.history.HistoryEntry
import com.clipsync.android.history.HistoryFilter
import kotlinx.coroutines.launch
import java.text.DateFormat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun HistoryScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val history = remember { ClipboardHistory.get(context) }
    val options by history.options.collectAsState()
    val entries by history.entries.collectAsState()
    val storageError by history.error.collectAsState()
    val scope = rememberCoroutineScope()
    val focusManager = LocalFocusManager.current
    val keyboard = LocalSoftwareKeyboardController.current
    val density = androidx.compose.ui.platform.LocalDensity.current
    val imeInsets = WindowInsets.ime
    var query by rememberSaveable { mutableStateOf("") }
    var searchFocused by remember { mutableStateOf(false) }
    var source by rememberSaveable { mutableStateOf(HistoryFilter.ALL) }
    var confirmClear by remember { mutableStateOf(false) }
    var datePreset by rememberSaveable { mutableStateOf(HistoryDatePreset.ANY) }
    var customFrom by rememberSaveable { mutableStateOf<Long?>(null) }
    var customTo by rememberSaveable { mutableStateOf<Long?>(null) }
    var pinnedOnly by rememberSaveable { mutableStateOf(false) }
    var dateMenu by remember { mutableStateOf(false) }
    var showRangePicker by remember { mutableStateOf(false) }
    LaunchedEffect(imeInsets, density) {
        var wasVisible = imeInsets.getBottom(density) > 0
        snapshotFlow { imeInsets.getBottom(density) > 0 }.collect { visible ->
            if (wasVisible && !visible && searchFocused) {
                focusManager.clearFocus(force = true)
                searchFocused = false
            }
            wasVisible = visible
        }
    }
    BackHandler {
        if (searchFocused) {
            keyboard?.hide()
            focusManager.clearFocus(force = true)
            searchFocused = false
        } else onBack()
    }
    LaunchedEffect(Unit) { history.refresh() }

    val fromPc = entries.count { it.direction == "From PC" }
    val fromPhone = entries.count { it.direction == "From phone" }
    val visible = remember(entries, query, source, datePreset, customFrom, customTo, pinnedOnly) {
        HistoryFilter.apply(entries, query, source, datePreset, customFrom, customTo, pinnedOnly)
    }
    val filtersActive = query.isNotBlank() || source != HistoryFilter.ALL || datePreset != HistoryDatePreset.ANY || pinnedOnly
    val clearFilters = {
        query = ""; source = HistoryFilter.ALL; datePreset = HistoryDatePreset.ANY; customFrom = null; customTo = null; pinnedOnly = false
    }
    val dateLabel = run {
        val from = customFrom
        val to = customTo ?: from
        if (datePreset == HistoryDatePreset.CUSTOM && from != null && to != null) {
            val format = SimpleDateFormat("d MMM", Locale.getDefault())
            val first = format.format(Date(minOf(from, to)))
            val last = format.format(Date(maxOf(from, to)))
            if (first == last) first else "$first – $last"
        } else datePreset.label
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = {
                    Column {
                        Text("History")
                        if (options != null) Text(
                            "${entries.size} saved ${if (entries.size == 1) "item" else "items"}",
                            style = MaterialTheme.typography.labelSmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                },
                navigationIcon = {
                    IconButton(onClick = {
                        keyboard?.hide()
                        focusManager.clearFocus(force = true)
                        searchFocused = false
                        onBack()
                    }) { Icon(Icons.AutoMirrored.Outlined.ArrowBack, "Back") }
                },
            )
        },
        bottomBar = {
            if (options?.enabled == true && entries.isNotEmpty()) Surface(
                color = MaterialTheme.colorScheme.background,
                tonalElevation = 2.dp,
            ) {
                Row(
                    Modifier.fillMaxWidth().navigationBarsPadding().padding(horizontal = 20.dp, vertical = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween,
                ) {
                    Text("${visible.size} shown · ${entries.size} of ${options?.limit} items",
                        style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    TextButton(onClick = { confirmClear = true }, enabled = storageError == null) {
                        Text("Clear history", color = MaterialTheme.colorScheme.error)
                    }
                }
            }
        },
    ) { padding ->
        when {
            storageError != null -> Column(Modifier.fillMaxSize().padding(padding).padding(24.dp),
                horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                Text(storageError ?: "History unavailable")
                Button(onClick = { history.refresh() }) { Text("Retry") }
            }
            options == null -> Box(Modifier.fillMaxSize().padding(padding), contentAlignment = Alignment.Center) { CircularProgressIndicator() }
            options?.enabled == false -> Column(Modifier.fillMaxSize().padding(padding).padding(24.dp),
                horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                Icon(Icons.Outlined.History, null, Modifier.size(48.dp))
                Text("Clipboard history is off", style = MaterialTheme.typography.titleMedium, modifier = Modifier.padding(16.dp))
                Button(onClick = { history.update { it.copy(enabled = true) } }) { Text("Turn on history") }
            }
            else -> Column(
                Modifier.fillMaxSize().padding(padding).clickable(
                    interactionSource = remember { MutableInteractionSource() },
                    indication = null,
                ) {
                    if (searchFocused) {
                        keyboard?.hide()
                        focusManager.clearFocus(force = true)
                        searchFocused = false
                    }
                },
            ) {
                OutlinedTextField(
                    value = query,
                    onValueChange = { query = it },
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp)
                        .onFocusChanged { searchFocused = it.isFocused },
                    singleLine = true,
                    placeholder = { Text("Search clipboard history") },
                    leadingIcon = { Icon(Icons.Outlined.Search, contentDescription = null) },
                    trailingIcon = {
                        if (query.isNotEmpty()) IconButton(onClick = { query = "" }) {
                            Icon(Icons.Outlined.Close, "Clear search")
                        }
                    },
                    shape = MaterialTheme.shapes.medium,
                )
                Row(
                    Modifier.fillMaxWidth().padding(horizontal = 12.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    HistoryFilterChip("All", entries.size, source == HistoryFilter.ALL) { source = HistoryFilter.ALL }
                    HistoryFilterChip("From PC", fromPc, source == "From PC") { source = "From PC" }
                    HistoryFilterChip("From phone", fromPhone, source == "From phone") { source = "From phone" }
                }
                Row(
                    Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(horizontal = 12.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box {
                        FilterChip(
                            selected = datePreset != HistoryDatePreset.ANY,
                            onClick = { dateMenu = true },
                            label = { Text(dateLabel, maxLines = 1) },
                            leadingIcon = { Icon(Icons.Outlined.DateRange, contentDescription = null, modifier = Modifier.size(18.dp)) },
                            trailingIcon = { Icon(Icons.Outlined.ArrowDropDown, contentDescription = "Choose date filter", modifier = Modifier.size(18.dp)) },
                        )
                        DropdownMenu(expanded = dateMenu, onDismissRequest = { dateMenu = false }) {
                            HistoryDatePreset.entries.forEach { preset ->
                                DropdownMenuItem(
                                    text = { Text(if (preset == HistoryDatePreset.CUSTOM) "Custom range…" else preset.label) },
                                    onClick = {
                                        dateMenu = false
                                        if (preset == HistoryDatePreset.CUSTOM) showRangePicker = true else datePreset = preset
                                    },
                                    trailingIcon = if (preset == datePreset) {
                                        { Icon(Icons.Outlined.Check, contentDescription = "Selected") }
                                    } else null,
                                )
                            }
                        }
                    }
                    FilterChip(
                        selected = pinnedOnly,
                        onClick = { pinnedOnly = !pinnedOnly },
                        label = { Text("Pinned only", maxLines = 1) },
                        leadingIcon = { Icon(Icons.Outlined.PushPin, contentDescription = null, modifier = Modifier.size(18.dp)) },
                    )
                    if (filtersActive) TextButton(onClick = clearFilters) { Text("Clear filters") }
                }
                when {
                    entries.isEmpty() -> Column(
                        Modifier.fillMaxWidth().weight(1f).padding(24.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.Center,
                    ) {
                        Icon(Icons.Outlined.History, null, Modifier.size(48.dp))
                        Text("No clipboard history yet", style = MaterialTheme.typography.titleMedium, modifier = Modifier.padding(16.dp))
                        Text(
                            "Copy text, then return to FerryClip to save it here. Clips received from your PC and Send to PC are also saved.",
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                    visible.isEmpty() -> Column(Modifier.fillMaxSize().padding(24.dp), horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.Center) {
                        Text("No results", style = MaterialTheme.typography.titleMedium)
                        Text("No clips match these filters. Try another date range or search.", color = MaterialTheme.colorScheme.onSurfaceVariant)
                        if (filtersActive) TextButton(onClick = clearFilters, modifier = Modifier.padding(top = 8.dp)) { Text("Clear filters") }
                    }
                    else -> LazyColumn(
                        Modifier.fillMaxSize(),
                        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 12.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        val groups = visible.groupBy { HistoryFilter.todayGroup(it.timestamp) }
                        for (group in listOf("Today", "Yesterday", "Earlier")) {
                            val groupEntries = groups[group].orEmpty()
                            if (groupEntries.isNotEmpty()) {
                                item(key = "heading:$group") {
                                    Text(group, modifier = Modifier.fillMaxWidth().padding(start = 4.dp, top = 4.dp),
                                        style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                items(groupEntries, key = { it.id }) { entry ->
                                    HistoryEntryCard(entry, onCopy = {
                                        scope.launch {
                                            try {
                                                val text = history.payload(entry.id)
                                                if (text == null) Toast.makeText(context, "Preview only — full clip was not saved", Toast.LENGTH_SHORT).show()
                                                else {
                                                    com.clipsync.android.service.SyncRuntime.receiver.engine.hashGuard.observeLocal(text)
                                                    val clip = android.content.ClipData.newPlainText("FerryClip history", text)
                                                    clip.description.extras = com.clipsync.android.clipboard.ClipboardWriter.ownExtras()
                                                    context.getSystemService(android.content.ClipboardManager::class.java).setPrimaryClip(clip)
                                                    Toast.makeText(context, "Copied to clipboard", Toast.LENGTH_SHORT).show()
                                                }
                                            } catch (_: Exception) {
                                                Toast.makeText(context, "Could not copy this clip", Toast.LENGTH_SHORT).show()
                                            }
                                        }
                                    }, onDelete = { history.delete(entry.id) }, onPin = {
                                        history.setPinned(entry.id, !entry.pinned)
                                        Toast.makeText(context, if (entry.pinned) "Clip unpinned" else "Clip pinned", Toast.LENGTH_SHORT).show()
                                    })
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showRangePicker) {
        val pickerState = rememberDateRangePickerState(
            initialSelectedStartDateMillis = customFrom?.let(HistoryFilter::localDayToPicker),
            initialSelectedEndDateMillis = customTo?.let(HistoryFilter::localDayToPicker),
        )
        DatePickerDialog(
            onDismissRequest = { showRangePicker = false },
            confirmButton = {
                TextButton(enabled = pickerState.selectedStartDateMillis != null, onClick = {
                    pickerState.selectedStartDateMillis?.let { start ->
                        customFrom = HistoryFilter.pickerDayToLocal(start)
                        customTo = HistoryFilter.pickerDayToLocal(pickerState.selectedEndDateMillis ?: start)
                        datePreset = HistoryDatePreset.CUSTOM
                    }
                    showRangePicker = false
                }) { Text("Apply") }
            },
            dismissButton = { TextButton(onClick = { showRangePicker = false }) { Text("Cancel") } },
        ) {
            DateRangePicker(
                state = pickerState,
                modifier = Modifier.weight(1f),
                title = { Text("Filter history by date", Modifier.padding(start = 24.dp, end = 12.dp, top = 16.dp)) },
            )
        }
    }

    if (confirmClear) AlertDialog(
        onDismissRequest = { confirmClear = false },
        title = { Text("Clear clipboard history?") },
        text = { Text("All ${entries.size} saved ${if (entries.size == 1) "item" else "items"} will be deleted from this phone. This cannot be undone.") },
        confirmButton = {
            TextButton(onClick = {
                scope.launch {
                    try {
                        val currentClipboardText = runCatching {
                            context.getSystemService(android.content.ClipboardManager::class.java)
                                .primaryClip?.let { clip ->
                                    if (clip.itemCount > 0) clip.getItemAt(0).text?.toString() else null
                                }
                        }.getOrNull()
                        history.clear(suppressLocalText = currentClipboardText)
                        confirmClear = false
                        Toast.makeText(context, "History cleared", Toast.LENGTH_SHORT).show()
                    } catch (_: Exception) {
                        Toast.makeText(context, "Could not clear history", Toast.LENGTH_SHORT).show()
                    }
                }
            }) {
                Text("Clear history", color = MaterialTheme.colorScheme.error)
            }
        },
        dismissButton = { TextButton(onClick = { confirmClear = false }) { Text("Cancel") } },
    )
}

@Composable
private fun RowScope.HistoryFilterChip(label: String, count: Int, selected: Boolean, onClick: () -> Unit) {
    FilterChip(
        selected = selected,
        onClick = onClick,
        label = { Text("$label ($count)", maxLines = 1) },
        modifier = Modifier.weight(1f),
    )
}

/** Upper bound on characters rendered in an expanded card; full clips (up to 1 MB) stay available through Copy. */
private const val EXPANDED_DISPLAY_CHARS = 20_000

@Composable
private fun HistoryEntryCard(entry: HistoryEntry, onCopy: () -> Unit, onDelete: () -> Unit, onPin: () -> Unit) {
    // Tapping the clip toggles between the two-line preview and the full text; only the Copy button copies.
    var expanded by rememberSaveable(entry.id) { mutableStateOf(false) }
    var overflows by remember(entry.id) { mutableStateOf(false) }
    val fullText = entry.searchableText
    val expandedText = remember(fullText) {
        if (fullText.length <= EXPANDED_DISPLAY_CHARS) fullText
        else fullText.substring(0, if (fullText[EXPANDED_DISPLAY_CHARS - 1].isHighSurrogate()) EXPANDED_DISPLAY_CHARS - 1 else EXPANDED_DISPLAY_CHARS)
    }
    val canExpand = expanded || overflows || fullText.length > entry.preview.length
    Surface(
        shape = MaterialTheme.shapes.large,
        color = MaterialTheme.colorScheme.surfaceContainerLow,
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant),
        modifier = Modifier.fillMaxWidth().animateContentSize(),
    ) {
        Row(Modifier.padding(start = 16.dp, end = 8.dp, top = 12.dp, bottom = 12.dp),
            verticalAlignment = if (expanded) Alignment.Top else Alignment.CenterVertically) {
            Column(
                Modifier.weight(1f).clickable(
                    enabled = canExpand,
                    onClickLabel = if (expanded) "Collapse clip" else "Expand clip",
                ) { expanded = !expanded },
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                if (expanded) Text(expandedText)
                else Text(entry.preview, maxLines = 2, overflow = TextOverflow.Ellipsis,
                    onTextLayout = { if (it.hasVisualOverflow) overflows = true })
                if (expanded && expandedText.length < fullText.length) Text(
                    "Showing the first ${"%,d".format(expandedText.length)} characters · use Copy for the full clip",
                    style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(entry.direction + " · " + DateFormat.getDateTimeInstance(DateFormat.SHORT, DateFormat.SHORT).format(Date(entry.timestamp)),
                        style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    if (canExpand) Icon(
                        if (expanded) Icons.Outlined.ExpandLess else Icons.Outlined.ExpandMore, contentDescription = null,
                        modifier = Modifier.padding(start = 4.dp).size(16.dp), tint = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                if (entry.pinned) Text("Pinned", style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.primary)
                if (entry.previewOnly) Text("Preview only · clip exceeds 1 MB", style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            IconButton(onClick = onPin) {
                Icon(Icons.Outlined.PushPin, if (entry.pinned) "Unpin entry" else "Pin entry",
                    tint = if (entry.pinned) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant)
            }
            TextButton(onClick = onCopy, contentPadding = PaddingValues(horizontal = 8.dp)) { Text("Copy") }
            IconButton(onClick = onDelete) { Icon(Icons.Outlined.DeleteOutline, "Delete entry") }
        }
    }
}
