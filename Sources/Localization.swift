import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case english
    case italian

    var id: String { rawValue }

    var settingsTitleKey: String {
        switch self {
        case .system: return "language.system"
        case .english: return "language.english"
        case .italian: return "language.italian"
        }
    }

    var resolvedCode: String {
        switch self {
        case .system:
            let preferred = Locale.preferredLanguages.first ?? "en"
            return preferred.hasPrefix("it") ? "it" : "en"
        case .english:
            return "en"
        case .italian:
            return "it"
        }
    }
}

enum L10n {
    static func t(_ key: String, language: AppLanguage, _ args: CVarArg...) -> String {
        let table = language.resolvedCode == "it" ? italian : english
        let format = table[key] ?? english[key] ?? key
        guard !args.isEmpty else { return format }
        return withVaList(args) { pointer in
            NSString(format: format, locale: Locale(identifier: language.resolvedCode), arguments: pointer) as String
        }
    }

    static func t(_ key: String, language: AppLanguage, arguments: [CVarArg]) -> String {
        let table = language.resolvedCode == "it" ? italian : english
        let format = table[key] ?? english[key] ?? key
        guard !arguments.isEmpty else { return format }
        return withVaList(arguments) { pointer in
            NSString(format: format, locale: Locale(identifier: language.resolvedCode), arguments: pointer) as String
        }
    }

    private static let english: [String: String] = [
        "nav.library": "Library",
        "nav.discover": "Discover",
        "nav.settings": "Settings",

        "toolbar.stop": "Stop",
        "toolbar.settings": "Settings",
        "menu.settings": "Settings…",
        "menu.open": "Open SwishPro",
        "menu.open_interface": "Open Interface",
        "menu.stop_wallpaper": "Stop wallpaper",
        "menu.quit": "Quit",
        "menu.cpu_usage": "CPU usage",
        "menu.status_running": "Wallpaper running",
        "menu.status_idle": "Idle",

        "sidebar.import": "Import",
        "sidebar.import_video": "Video…",
        "sidebar.import_shader": "Shader…",
        "sidebar.library": "Library",
        "sidebar.active": "active",
        "sidebar.apply": "Apply",
        "sidebar.delete": "Delete",
        "sidebar.running": "Wallpaper running",
        "sidebar.idle": "No wallpaper active",
        "sidebar.monitors_one": "%d display active",
        "sidebar.monitors_other": "%d displays active",

        "library.search": "Search",
        "library.filter_all": "All",
        "library.filter_video": "Video",
        "library.filter_shader": "Shader",
        "library.empty_title": "No content selected",
        "library.empty_body": "Choose an item from the library, or import a video or shader.",
        "library.apply_all": "Apply to all displays",
        "library.stop": "Stop",
        "library.delete": "Delete",
        "library.fit_display": "Fit to display",
        "library.fit_display_help": "Upscale this video to your Mac’s native pixel resolution with Lanczos filtering.",
        "library.fit_display_working": "Rendering for %@…",
        "library.monitors": "Displays",
        "library.performance": "Performance",
        "library.performance_eco": "Eco",
        "library.performance_quality": "Quality",
        "library.origin": "Origin",
        "library.origin_imported": "Imported",
        "library.origin_builtin": "Built-in",
        "library.file": "File",
        "library.kind_video": "Video",
        "library.kind_shader": "Web shader",
        "library.running_suffix": "%@ · running",

        "discover.title": "Discover",
        "discover.subtitle": "Royalty-free videos from Pixabay. Import them into your local library.",
        "discover.need_key": "A Pixabay API key is required.",
        "discover.open_settings": "Open Settings",
        "discover.search_placeholder": "Search videos",
        "discover.quality": "Quality",
        "discover.search": "Search",
        "discover.no_results": "No results",
        "discover.import": "Import",
        "discover.source": "Source: Pixabay",
        "discover.pixabay": "Pixabay",

        "quality.auto": "Auto (display)",
        "quality.low": "Low",
        "quality.medium": "Medium",
        "quality.high": "High",
        "quality.max": "Maximum",

        "settings.language": "Language",
        "settings.language_footer": "Switches the app interface language.",
        "language.system": "System",
        "language.english": "English",
        "language.italian": "Italian",

        "settings.startup": "Startup",
        "settings.launch_at_login": "Open at login",
        "settings.performance": "Performance",
        "settings.eco_mode": "Eco mode",
        "settings.eco_footer": "Reduces video bitrate and rendering overhead.",
        "settings.pixabay": "Pixabay",
        "settings.api_key": "API Key",
        "settings.download_quality": "Download quality",
        "settings.download_quality_footer": "Auto picks the Pixabay variant closest to your display’s native pixel resolution.",
        "settings.pixabay_docs": "Pixabay API documentation",
        "settings.pixabay_footer": "The key stays local on your Mac.",
        "settings.system": "System",
        "settings.monitors": "Displays",
        "settings.resolution": "Detected resolution",
        "settings.library": "Library",
        "settings.library_count": "%d items",
        "settings.status": "Status",
        "settings.status_active": "Active",
        "settings.status_stopped": "Stopped",
        "settings.current": "Current",
        "settings.about": "About",
        "settings.version": "Version",
        "settings.about_body": "Local app for live wallpapers on macOS.",

        "panel.choose_videos": "Select one or more videos",
        "panel.choose_shaders": "Select one or more HTML shaders",

        "status.no_valid_video": "No valid video selected.",
        "status.imported_videos": "Imported %d video(s).",
        "status.no_valid_shader": "No valid HTML shader selected.",
        "status.imported_shaders": "Imported %d shader(s).",
        "status.removed": "Removed “%@”.",
        "status.select_wallpaper": "Select a wallpaper from the library.",
        "status.applied_monitors": "Applied to %d display(s).",
        "status.fit_working": "Upscaling video to display resolution…",
        "status.fit_done": "Created display-fit version (%d×%d).",
        "status.fit_already": "This video already covers your display resolution.",
        "status.fit_failed": "Could not create the display-fit version.",
        "status.stopped": "Wallpaper stopped.",
        "status.login_on": "Open at login enabled.",
        "status.login_off": "Open at login disabled.",
        "status.eco_on": "Eco mode on.",
        "status.eco_off": "Eco mode off.",
        "status.pixabay_imported": "Imported from Pixabay: %@",
        "status.pixabay_need_key": "Enter your Pixabay API key in Settings.",
        "status.pixabay_no_results": "No results for this search.",
        "status.pixabay_import_failed": "Could not import the Pixabay video.",
    ]

    private static let italian: [String: String] = [
        "nav.library": "Libreria",
        "nav.discover": "Scopri",
        "nav.settings": "Impostazioni",

        "toolbar.stop": "Ferma",
        "toolbar.settings": "Impostazioni",
        "menu.settings": "Impostazioni…",
        "menu.open": "Apri SwishPro",
        "menu.open_interface": "Apri interfaccia",
        "menu.stop_wallpaper": "Ferma wallpaper",
        "menu.quit": "Esci",
        "menu.cpu_usage": "Utilizzo CPU",
        "menu.status_running": "Wallpaper attivo",
        "menu.status_idle": "Inattivo",

        "sidebar.import": "Importa",
        "sidebar.import_video": "Video…",
        "sidebar.import_shader": "Shader…",
        "sidebar.library": "Libreria",
        "sidebar.active": "attivo",
        "sidebar.apply": "Applica",
        "sidebar.delete": "Elimina",
        "sidebar.running": "Wallpaper in esecuzione",
        "sidebar.idle": "Nessun wallpaper attivo",
        "sidebar.monitors_one": "%d monitor attivo",
        "sidebar.monitors_other": "%d monitor attivi",

        "library.search": "Cerca",
        "library.filter_all": "Tutti",
        "library.filter_video": "Video",
        "library.filter_shader": "Shader",
        "library.empty_title": "Nessun contenuto selezionato",
        "library.empty_body": "Scegli un elemento dalla libreria, oppure importa un video o uno shader.",
        "library.apply_all": "Applica su tutti i monitor",
        "library.stop": "Ferma",
        "library.delete": "Elimina",
        "library.fit_display": "Adatta allo schermo",
        "library.fit_display_help": "Scala il video alla risoluzione nativa in pixel del Mac con filtro Lanczos.",
        "library.fit_display_working": "Rendering per %@…",
        "library.monitors": "Monitor",
        "library.performance": "Performance",
        "library.performance_eco": "Eco",
        "library.performance_quality": "Qualità",
        "library.origin": "Origine",
        "library.origin_imported": "Importato",
        "library.origin_builtin": "Integrato",
        "library.file": "File",
        "library.kind_video": "Video",
        "library.kind_shader": "Web shader",
        "library.running_suffix": "%@ · in esecuzione",

        "discover.title": "Scopri",
        "discover.subtitle": "Video royalty-free da Pixabay. Importali nella libreria locale.",
        "discover.need_key": "Serve una API key Pixabay.",
        "discover.open_settings": "Apri Impostazioni",
        "discover.search_placeholder": "Cerca video",
        "discover.quality": "Qualità",
        "discover.search": "Cerca",
        "discover.no_results": "Nessun risultato",
        "discover.import": "Importa",
        "discover.source": "Fonte: Pixabay",
        "discover.pixabay": "Pixabay",

        "quality.auto": "Auto (schermo)",
        "quality.low": "Bassa",
        "quality.medium": "Media",
        "quality.high": "Alta",
        "quality.max": "Massima",

        "settings.language": "Lingua",
        "settings.language_footer": "Cambia la lingua dell’interfaccia.",
        "language.system": "Sistema",
        "language.english": "English",
        "language.italian": "Italiano",

        "settings.startup": "Avvio",
        "settings.launch_at_login": "Avvio automatico al login",
        "settings.performance": "Performance",
        "settings.eco_mode": "Modalità Eco",
        "settings.eco_footer": "Riduce bitrate video e overhead di rendering.",
        "settings.pixabay": "Pixabay",
        "settings.api_key": "API Key",
        "settings.download_quality": "Qualità download",
        "settings.download_quality_footer": "Auto sceglie la variante Pixabay più vicina alla risoluzione nativa in pixel del display.",
        "settings.pixabay_docs": "Documentazione Pixabay API",
        "settings.pixabay_footer": "La key resta in locale sul tuo Mac.",
        "settings.system": "Sistema",
        "settings.monitors": "Monitor",
        "settings.resolution": "Risoluzione rilevata",
        "settings.library": "Libreria",
        "settings.library_count": "%d elementi",
        "settings.status": "Stato",
        "settings.status_active": "Attivo",
        "settings.status_stopped": "Fermo",
        "settings.current": "Corrente",
        "settings.about": "Informazioni",
        "settings.version": "Versione",
        "settings.about_body": "App locale per live wallpaper su macOS.",

        "panel.choose_videos": "Seleziona uno o più video",
        "panel.choose_shaders": "Seleziona uno o più shader HTML",

        "status.no_valid_video": "Nessun video valido selezionato.",
        "status.imported_videos": "Importati %d video.",
        "status.no_valid_shader": "Nessuno shader HTML valido selezionato.",
        "status.imported_shaders": "Importati %d shader.",
        "status.removed": "Rimosso “%@”.",
        "status.select_wallpaper": "Seleziona un wallpaper dalla libreria.",
        "status.applied_monitors": "Applicato su %d monitor.",
        "status.fit_working": "Upscaling del video alla risoluzione del display…",
        "status.fit_done": "Creata versione adattata (%d×%d).",
        "status.fit_already": "Questo video copre già la risoluzione del display.",
        "status.fit_failed": "Impossibile creare la versione adattata allo schermo.",
        "status.stopped": "Wallpaper fermato.",
        "status.login_on": "Avvio al login attivo.",
        "status.login_off": "Avvio al login disattivato.",
        "status.eco_on": "Modalità Eco attiva.",
        "status.eco_off": "Modalità Eco disattivata.",
        "status.pixabay_imported": "Importato da Pixabay: %@",
        "status.pixabay_need_key": "Inserisci la tua API key Pixabay in Impostazioni.",
        "status.pixabay_no_results": "Nessun risultato per questa ricerca.",
        "status.pixabay_import_failed": "Impossibile importare il video da Pixabay.",
    ]
}
