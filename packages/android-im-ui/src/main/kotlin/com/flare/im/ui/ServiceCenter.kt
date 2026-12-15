package com.flare.im.ui

import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.key
import androidx.compose.runtime.produceState
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp

/** Searching spans the visible catalog, independent of the current tab. */
internal class ServiceSections(private val services: FlareMeServices, query: String, category: FlareServiceGroup?) {
    private val keyword = query.trim()
    private val grouped = services.catalog.groupBy(services::groupFor)
    val categories = grouped.keys
    val selected = category?.takeIf { categories.size > 1 && it in categories }
    val searching = keyword.isNotEmpty()
    val showTiles = !searching && selected == null && services.items.isNotEmpty()
    val rows = if (searching) {
        services.catalog.filter { it.label.contains(keyword, ignoreCase = true) }
    } else emptyList()
    val groups = if (selected == null) grouped else grouped.filterKeys { it == selected }
    val ordered = if (searching) rows else groups.values.flatten()

    fun shown(limit: Int) = ordered.take(limit)

    val showRecent get() = !searching && selected == null

    fun recent(ids: List<String>): List<SettingsItem> {
        if (!showRecent || ids.isEmpty()) return emptyList()
        val visible = services.catalog.associateBy { it.key }
        return ids.distinct().mapNotNull(visible::get)
    }
}

private const val SERVICE_BATCH = 20

/** The host owns the page header, management route and filter state across navigation. */
@Composable
fun ServiceCenter(
    services: FlareMeServices,
    query: String,
    onQuery: (String) -> Unit,
    category: FlareServiceGroup?,
    onCategory: (FlareServiceGroup?) -> Unit,
    onOpen: (SettingsItem) -> Unit,
    onPermissions: (() -> Unit)? = null,
    summaries: Map<String, suspend () -> String?> = emptyMap(),
    recentIds: List<String> = emptyList(),
    onClearRecent: (() -> Unit)? = null,
    recentError: String? = null,
    onRetryRecent: (() -> Unit)? = null,
) {
    val copy = LocalFlareAppStrings.current
    val sections = remember(services, query, category) { ServiceSections(services, query, category) }
    var limit by remember(query, category) { mutableIntStateOf(SERVICE_BATCH) }
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState())) {
        Column(Modifier.padding(start = pageInset, end = pageInset, top = FlareSizes.spacingMd, bottom = FlareSizes.spacingSm)) {
            SearchBar(value = query, onValueChange = onQuery, placeholder = copy.meSearchServices)
        }
        if (sections.showTiles) {
            SettingsHeading(copy.meFrequentServices)
            ServiceTiles(services.items, current = null, onEntry = onOpen)
        }
        val recent = sections.recent(recentIds)
        if (recent.isNotEmpty()) {
            ServiceHeading(copy.meRecentServices, flareStrings().clear, onClearRecent)
            recent.forEach { SettingsRow(it.withServiceTile(), onSelect = onOpen) }
        }
        if (sections.showRecent && recentError != null) {
            ServiceHeading(recentError, flareStrings().retry, onRetryRecent)
        }
        if (!sections.searching && sections.categories.size > 1) {
            ServiceTabs(sections.categories, sections.selected, onCategory)
        }
        when {
            sections.groups.isEmpty() || (sections.searching && sections.rows.isEmpty()) -> EmptyState(
                icon = "search",
                title = if (sections.searching) copy.meServicesNoMatch else copy.meServicesEmpty,
                description = copy.meServicesNoMatchHint,
            )
            else -> {
                var previous: FlareServiceGroup? = null
                for (item in sections.shown(limit)) {
                    val group = services.groupFor(item)
                    if (!sections.searching && group != previous) SettingsHeading(group.label(copy))
                    previous = group
                    val load = summaries[item.key]
                    key(item.key, load) {
                        val summary = if (load == null) null else produceState<String?>(null) { value = load() }.value
                        SettingsRow(item.copy(description = summary ?: item.description).withServiceTile(), onSelect = onOpen)
                    }
                }
                if (limit < sections.ordered.size) Button(
                    label = flareStrings().loadMore, block = true, appearance = FlareButtonAppearance.Text,
                    onClick = { limit += SERVICE_BATCH },
                )
            }
        }
        if (onPermissions != null) {
            SettingsBand()
            SettingsRow(
                SettingsItem(
                    "pluginConsents", copy.settingsServicePermissions, "key",
                    detail = copy.settingsServicePermissionsScope,
                ).withServiceTile(),
                onSelect = { onPermissions() },
            )
        }
    }
}

@Composable
private fun ServiceHeading(title: String, action: String, onClick: (() -> Unit)?) {
    Row(Modifier.fillMaxWidth().padding(end = pageInset), verticalAlignment = Alignment.CenterVertically) {
        SettingsHeading(title, Modifier.weight(1f))
        Button(
            label = action, variant = FlareButtonVariant.Text, appearance = FlareButtonAppearance.Text,
            maintainTouchTarget = true, disabled = onClick == null, onClick = onClick,
        )
    }
}

@Composable
private fun ServiceTabs(
    groups: Set<FlareServiceGroup>,
    selected: FlareServiceGroup?,
    onSelect: (FlareServiceGroup?) -> Unit,
) {
    val copy = LocalFlareAppStrings.current
    val options = listOf(FlareFilterTabOption("", copy.meServiceAll)) +
        groups.map { FlareFilterTabOption(it.name, it.label(copy)) }
    val value = selected?.name.orEmpty()
    val shown = options.take(4)
    var open by remember { mutableStateOf(false) }
    fun choose(key: String) {
        open = false
        onSelect(groups.firstOrNull { it.name == key })
    }
    BoxWithConstraints(Modifier.fillMaxWidth().padding(start = pageInset)) {
        val maxButtonWidth = maxWidth / 3
        val overflow = options.drop(shown.size).firstOrNull { it.value == value }
        FilterTabs(
            options = shown, selected = value, onSelect = ::choose,
            trailing = if (shown.size == options.size) null else {
                { ServiceOverflow(overflow?.label ?: flareStrings().more, maxButtonWidth) { open = true } }
            },
        )
    }
    if (open) BottomSheet(title = copy.meServiceCategories, onClose = { open = false }) {
        Column(Modifier.verticalScroll(rememberScrollState())) {
            options.forEach { option ->
                val current = option.value == value
                SettingsRow(
                    SettingsItem(option.value, option.label, kind = FlareSettingKind.Select, value = current),
                    current = current, onSelect = { choose(it.key) },
                )
            }
        }
    }
}

@Composable
private fun ServiceOverflow(label: String, width: Dp, onOpen: () -> Unit) {
    val copy = LocalFlareAppStrings.current
    Button(
        appearance = FlareButtonAppearance.Text, variant = FlareButtonVariant.Text,
        maintainTouchTarget = true, onClick = onOpen,
    ) {
        Row(Modifier.widthIn(max = width), verticalAlignment = Alignment.CenterVertically) {
            Text(
                label, color = flareColors().primaryText, maxLines = 1, overflow = TextOverflow.Ellipsis,
                fontSize = FlareSizes.fontSizeLg,
                modifier = Modifier.weight(1f, fill = false).clearAndSetSemantics {
                    contentDescription = copy.meServiceAllCategories
                },
            )
            FlareIcon("chevron-down", size = FlareSizes.iconSizeXs, tint = flareColors().primaryText)
        }
    }
}
