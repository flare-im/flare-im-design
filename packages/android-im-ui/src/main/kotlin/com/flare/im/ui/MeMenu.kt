package com.flare.im.ui

/** A built-in 我 page destination; its id is also the host's route name. */
enum class FlareMeMenuBuiltin(val id: String) { Moments("moments"), Reports("reports"), Invite("invite"), Settings("settings") }

/**
 * One item of the IM SDK's `features.meMenu`, as the kit reads it: a built-in destination ([kind] `builtin`, [id]
 * moments / reports / invite / settings) or a plugin page entry ([kind] `plugin`, [id] `plugin:<contributionId>`, its
 * [title]). [icon] is a kit icon name; [order] is the SDK's sort key (the kit keeps the given order).
 */
data class FlareMeMenuItem(
    val kind: String,
    val id: String,
    val icon: String? = null,
    val title: String? = null,
    val order: Int = 0,
    /** The SDK's upgrade placeholder (`upgrade: {minBuild?}`): this build cannot open the plugin's page yet. The row keeps its place and label and carries the 「需更新」 tag. */
    val upgrade: FlareMeMenuUpgrade? = null,
)

/** A 我 page item this build cannot open yet: the first build that can, when the catalog says. */
data class FlareMeMenuUpgrade(val minBuild: Long? = null)

/** The `features.meMenu` result: the items in the SDK's order, and whether the switches and catalog were all read. */
data class FlareMeMenu(val items: List<FlareMeMenuItem>, val complete: Boolean = true) {
    companion object {
        /**
         * The IM SDK's `features.meMenu` JSON (`{items: [{kind, id, icon?, title?, order, …}], complete}`) as the kit
         * reads it; fields the kit does not use are skipped. Malformed JSON reads as an empty, incomplete menu.
         */
        fun parse(json: String): FlareMeMenu {
            val root = runCatching { FlareJson.parse(json) }.getOrNull() as? Map<*, *> ?: return FlareMeMenu(emptyList(), complete = false)
            return parse(root)
        }

        /** Accept a generated menu's map directly, without a JSON round trip. */
        fun parse(root: Map<*, *>): FlareMeMenu {
            val items = (root["items"] as? List<*>).orEmpty().mapNotNull { raw ->
                val item = raw as? Map<*, *> ?: return@mapNotNull null
                val kind = item["kind"] as? String ?: return@mapNotNull null
                val id = item["id"] as? String ?: return@mapNotNull null
                FlareMeMenuItem(
                    kind = kind,
                    id = id,
                    icon = item["icon"] as? String,
                    title = item["title"] as? String,
                    order = (item["order"] as? Number)?.toInt() ?: 0,
                    upgrade = (item["upgrade"] as? Map<*, *>)?.let { FlareMeMenuUpgrade((it["minBuild"] as? Number)?.toLong()) },
                )
            }
            return FlareMeMenu(items, complete = root["complete"] == true)
        }
    }
}

enum class FlareServiceGroup {
    Assets, Collaboration, Activity, Identity, Other;

    internal fun label(copy: FlareAppStrings) = when (this) {
        Assets -> copy.meServiceAssets
        Collaboration -> copy.meServiceCollaboration
        Activity -> copy.meServiceActivity
        Identity -> copy.meServiceIdentity
        Other -> copy.meServiceOther
    }
}

/** The SDK's presentation order and categories. An empty pin list is intentional. */
data class FlareServiceLayout(
    val pinnedIds: List<String>,
    val groups: Map<String, FlareServiceGroup>,
    val hiddenIds: List<String>,
)

/** Shared by the profile, the service center and management. Only management shows [hidden]. */
data class FlareMeServices(
    val items: List<SettingsItem>,
    val catalog: List<SettingsItem>,
    val groups: Map<String, FlareServiceGroup> = emptyMap(),
    val hidden: List<SettingsItem> = emptyList(),
) {
    private val many get() = catalog.size + hidden.size > 1
    val heading: Boolean get() = many && items.isNotEmpty()
    val all: Boolean get() = many && catalog.isNotEmpty()
    internal fun groupFor(item: SettingsItem) = groups[item.key] ?: FlareServiceGroup.Other
    internal val others get() = catalog.filterNot { entry -> items.any { it.key == entry.key } }

    companion object {
        const val MAX_TILES = 4
    }
}

/** [allServices] is the visible catalog in SDK order, independent of the profile's pin order. */
data class FlareMePage(
    val services: FlareMeServices?,
    val records: List<SettingsItem>,
    val settings: SettingsItem?,
) {
    val allServices get() = services?.catalog.orEmpty()

    companion object {
        const val ALL_SERVICES = "all-services"
        const val MANAGE_SERVICES = "manage-services"
    }
}

/**
 * The destinations below the identity row (spec/me-page-vectors.json). Preserve the SDK's order within
 * each group and the first supported occurrence of each id. Only personal records may read [summaries].
 * The host may pass its localized kit [strings] and override individual built-in [labels].
 */
fun flareMePage(
    menu: FlareMeMenu?,
    labels: Map<FlareMeMenuBuiltin, String> = emptyMap(),
    summaries: Map<String, String> = emptyMap(),
    locale: String = FlareAppStrings.zhCN.localeTag,
    strings: FlareStrings = if (locale.startsWith("en", ignoreCase = true)) flareStringsEnglish() else FlareStrings(),
    layout: FlareServiceLayout? = null,
): FlareMePage {
    val app = FlareAppStrings.forEnglish(locale.startsWith("en", ignoreCase = true))
    val services = mutableListOf<SettingsItem>()
    val records = mutableListOf<SettingsItem>()
    var settings: SettingsItem? = null
    val seen = HashSet<String>()
    for (item in menu?.items.orEmpty()) {
        if (item.id in seen) continue
        val icon = flareIconNameOrFallback(item.icon) ?: FLARE_ICON_FALLBACK
        when (item.kind) {
            "builtin" -> {
                val builtin = FlareMeMenuBuiltin.entries.firstOrNull { it.id == item.id } ?: continue
                val label = labels[builtin]?.trim()?.takeIf { it.isNotEmpty() } ?: when (builtin) {
                    FlareMeMenuBuiltin.Moments -> app.meMyMoments
                    FlareMeMenuBuiltin.Reports -> strings.meMenuReports
                    FlareMeMenuBuiltin.Invite -> strings.meMenuInvite
                    FlareMeMenuBuiltin.Settings -> strings.meMenuSettings
                }
                if (builtin == FlareMeMenuBuiltin.Settings) {
                    settings = SettingsItem(item.id, label, icon)
                } else {
                    val detail = summaries[item.id]?.trim()?.takeIf { it.isNotEmpty() }
                    records += SettingsItem(item.id, label, icon, detail = detail)
                }
            }
            "plugin" -> services += SettingsItem(
                key = item.id,
                label = item.title?.trim()?.takeIf { it.isNotEmpty() } ?: strings.meMenuPluginFallback,
                icon = icon,
                tag = if (item.upgrade != null) strings.pluginUpgradeBadge else null,
            )
            else -> continue
        }
        seen += item.id
    }
    return FlareMePage(services.project(layout), records, settings)
}

private fun List<SettingsItem>.project(layout: FlareServiceLayout?): FlareMeServices? {
    val allowed = if (layout == null) this else filter { it.key in layout.groups }
    if (allowed.isEmpty()) return null
    val hiddenIds = layout?.hiddenIds.orEmpty().toSet()
    val (hidden, catalog) = allowed.partition { it.key in hiddenIds }
    val byId = catalog.associateBy { it.key }
    val pins = (layout?.pinnedIds?.distinct() ?: byId.keys)
        .mapNotNull(byId::get).take(FlareMeServices.MAX_TILES)
    return FlareMeServices(pins, catalog, layout?.groups.orEmpty(), hidden)
}
