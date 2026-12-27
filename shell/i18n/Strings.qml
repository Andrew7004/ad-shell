pragma Singleton
import QtQuick

QtObject {
    // Top bar & audio
    readonly property string audioVolume: "Volumen"
    readonly property string audioMuted: "Silencio"
    readonly property string audioDefaultOutput: "Audio del sistema"
    // TopBar & Window Switcher
    readonly property string switcherMinimized: "Minimizada"
    readonly property string kjMenuSettings: "Configuración"
    readonly property string kjMenuFiles: "Archivos"
    readonly property string kjMenuApps: "Aplicaciones"

    // Files Manager (FilesWindow)
    readonly property string filesTitle: "Archivos"
    readonly property string filesPlaces: "LUGARES"
    readonly property string filesDevices: "DISPOSITIVOS"
    readonly property string filesFilterPlaceholder: "Filtrar..."
    readonly property string filesEmptyFolder: "Esta carpeta está vacía"
    readonly property string filesNoMatches: "Sin coincidencias"
    readonly property string filesArchiveBadge: "Comprimido"
    readonly property string filesTruncatedNotice: "Mostrando primeros 2000 elementos"
    readonly property string filesItemsSingular: "elemento"
    readonly property string filesItemsPlural: "elementos"
    readonly property string filesSelectedSingular: "seleccionado"
    readonly property string filesSelectedPlural: "seleccionados"
    readonly property string filesCtxOpen: "Abrir"
    readonly property string filesCtxExtractHere: "Extraer aquí"
    readonly property string filesCtxExtractTo: "Extraer en..."
    readonly property string filesCtxCompressZip: "Comprimir en .zip"
    readonly property string filesCtxCopy: "Copiar"
    readonly property string filesCtxCut: "Cortar"
    readonly property string filesCtxPaste: "Pegar"
    readonly property string filesCtxRename: "Renombrar"
    readonly property string filesCtxCopyPath: "Copiar ruta"
    readonly property string filesCtxRestore: "Restaurar"
    readonly property string filesCtxTrash: "Mover a la papelera"
    readonly property string filesNewFolderTitle: "Nueva carpeta"
    readonly property string filesNewFolderPlaceholder: "Nombre de la carpeta..."
    readonly property string filesRenameTitle: "Renombrar elemento"
    readonly property string filesExtractToTitle: "Extraer en carpeta"
    readonly property string filesExtractToPlaceholder: "Ruta destino..."
    readonly property string filesPasswordTitle: "Archivo protegido"
    readonly property string filesPasswordDesc: "Ingresá la contraseña para extraer el archivo:"
    readonly property string filesPasswordPlaceholder: "Contraseña..."
    readonly property string filesExecWarnTitle: "Archivo ejecutable"
    readonly property string filesExecWarnDesc: "Por seguridad, no se ejecutan scripts ni binarios directamente. ¿Deseás abrirlo igualmente con la app asociada?"
    readonly property string filesExecOpenAnyway: "Abrir igualmente"
    readonly property string filesEmptyTrashBtn: "Vaciar papelera"
    readonly property string filesEmptyTrashTitle: "Vaciar papelera"
    readonly property string filesEmptyTrashDesc: "Se eliminarán permanentemente todos los elementos en la papelera."
    readonly property string filesPermDeleteTitle: "Eliminar permanentemente"
    readonly property string filesPermDeleteDesc: "Esta acción eliminará los elementos seleccionados sin pasar por la papelera y no se puede deshacer."
    readonly property string filesCtxDeletePerm: "Eliminar permanentemente"
    readonly property string filesCreateBtn: "Crear"
    readonly property string filesExtractBtn: "Extraer"
    readonly property string filesInvalidNameHint: "No se permiten barras (/), nombres vacíos ni . / .."

    // Application launcher
    readonly property string launcherSearchPlaceholder: "Buscar aplicaciones..."
    readonly property string launcherEmpty: "No se encontraron aplicaciones"

    // Greeter (greetd)
    readonly property string greeterTitle: "Iniciar sesión"
    readonly property string greeterSessionLabel: "Sesión Wayland"
    readonly property string greeterUserLabel: "Usuario"
    readonly property string greeterUserPlaceholder: "Nombre de usuario"
    readonly property string greeterPasswordLabel: "Contraseña"
    readonly property string greeterPasswordPlaceholder: "Ingresá tu contraseña"
    readonly property string greeterSubmit: "Entrar"
    readonly property string greeterAuthenticating: "Verificando..."
    readonly property string greeterLaunching: "Iniciando sesión..."
    readonly property string greeterUserRequired: "Ingresá un nombre de usuario"
    readonly property string greeterAuthFailed: "Usuario o contraseña incorrectos"
    readonly property string greeterUnavailable: "Servicio greetd no disponible"

    // Notifications
    readonly property string notificationFallbackApp: "Sistema"
    readonly property string notificationsTitle: "Notificaciones"
    readonly property string notificationsClearAll: "Limpiar todo"
    readonly property string notificationsEmpty: "Sin notificaciones pendientes"

    // Lock screen
    readonly property string lockTitle: "Sesión bloqueada"
    readonly property string lockPasswordPlaceholder: "Ingresá tu contraseña"
    readonly property string lockUnlock: "Desbloquear"
    readonly property string lockChecking: "Verificando..."
    readonly property string lockAuthFailed: "Contraseña incorrecta"
    readonly property string lockSuspend: "Suspender"

    // Theme & Settings
    readonly property string themeLight: "Claro"
    readonly property string themeDark: "Oscuro"
    readonly property string settingsTitle: "Configuración"
    readonly property string settingsSearchPlaceholder: "Buscar ajuste..."
    readonly property string settingsSearchResultsTitle: "Resultados de búsqueda"
    readonly property string settingsSearchEmptyPrefix: "Sin resultados para"
    readonly property string settingsSaved: "Cambios guardados"
    readonly property string settingsApplying: "Aplicando cambios..."
    readonly property string settingsSpecsCopied: "Especificaciones copiadas"
    readonly property string settingsTabSystem: "Sistema"
    readonly property string settingsTabAppearance: "Apariencia"
    readonly property string settingsTabTypography: "Tipografía"
    readonly property string settingsTabDisplay: "Pantalla"
    readonly property string settingsTabInput: "Teclado y entrada"
    readonly property string settingsTabShell: "Barra y clima"
    readonly property string settingsTabShortcuts: "Atajos e inicio"

    // Settings — System tab (Hardware Specifications)
    readonly property string settingsShellName: "kj-shell"
    readonly property string settingsShellVersion: "v1.0"
    readonly property string settingsCopySpecs: "Copiar especificaciones"
    readonly property string settingsCopied: "Copiado"
    readonly property string settingsHwCpu: "Procesador"
    readonly property string settingsHwGpu: "Gráficos"
    readonly property string settingsHwRam: "Memoria"
    readonly property string settingsHwBoard: "Placa base"
    readonly property string settingsHwStorage: "Almacenamiento"
    readonly property string settingsHwDisplay: "Pantalla"
    readonly property string settingsHwSession: "Entorno y sesión"
    readonly property string settingsConfigValid: "config.toml válido"
    readonly property string settingsConfigInvalid: "Error en config.toml"
    readonly property string settingsRefresh: "Actualizar"
    readonly property string settingsHintClose: "Cerrar"
    readonly property string settingsHintSearch: "Buscar"

    // Settings — Appearance tab
    readonly property string settingsSectionThemeMotion: "Tema y cinética"
    readonly property string settingsMotionLabel: "Cinética y animaciones"
    readonly property string settingsMotionDesc: "Curva de apertura y deslizamiento de controles"
    readonly property string settingsMotionSpring: "macOS Spring"
    readonly property string settingsMotionReduced: "Reducidas"
    readonly property string settingsMotionOff: "Sin animaciones"
    readonly property string settingsSectionGtk: "Aplicaciones GTK y Qt"
    readonly property string settingsGtkThemeLabel: "Tema GTK (GTK3 / GTK4)"
    readonly property string settingsGtkThemeDesc: "Sincronizado con gsettings y settings.ini"
    readonly property string settingsCursorPackLabel: "Tema de cursor"
    readonly property string settingsCursorSizeLabel: "Tamaño de cursor"
    readonly property string settingsQtSyncLabel: "Sincronizar apps Qt con Cerámica Coral"
    readonly property string settingsQtStyleLabel: "Estilo de controles Qt"
    readonly property string settingsQtMissingBanner: "Instalá qt6ct para aplicar la paleta en apps Qt (sudo pacman -S qt6ct)"
    readonly property string settingsQtEnvHint: "Agregá QT_QPA_PLATFORMTHEME = \"qt6ct\" en [env] de umbriel/config.toml para activarlo en apps Qt"
    readonly property string settingsQtInactive: "Qt sin sincronizar"
    readonly property string settingsPreviewTitle: "Vista previa GTK y Qt"
    readonly property string settingsPreviewSecondary: "Secundario"
    readonly property string settingsPreviewPrimary: "Acción principal"

    // Settings — Typography tab (Phase 2)
    readonly property string settingsSectionFonts: "Familias tipográficas"
    readonly property string settingsUiFontLabel: "Fuente de interfaz"
    readonly property string settingsMonoFontLabel: "Fuente monoespaciada"
    readonly property string settingsFontSearchPlaceholder: "Filtrar fuentes instaladas..."
    readonly property string settingsFontAllToggle: "Todas"
    readonly property string settingsFontLoading: "Leyendo fuentes instaladas..."
    readonly property string settingsFontScaleLabel: "Escala base"
    readonly property string settingsFontRenderLabel: "Renderizado de glifos"
    readonly property string settingsFontRenderNative: "Nativo (1:1)"
    readonly property string settingsFontRenderQt: "Suavizado Qt"
    readonly property string settingsSectionFontPreview: "Vista previa en vivo"
    readonly property string settingsFontPreviewSampleTitle: "· Configuración Inicial — Documentación"
    readonly property string settingsFontSyncCaption: "Sincronizado con kj-shell, GTK y Qt"
    readonly property string settingsReset: "Restablecer"

    // Settings — Input tab (Phase 3)
    readonly property string settingsSectionKeyboard: "Teclado"
    readonly property string settingsKbLayoutsLabel: "Distribuciones activas"
    readonly property string settingsKbLayoutsDesc: "La primera distribución es la principal"
    readonly property string settingsKbAddLayout: "Agregar"
    readonly property string settingsKbCustomPlaceholder: "Código XKB (ej. br, fr)..."
    readonly property string settingsKbVariantLabel: "Variante de teclado"
    readonly property string settingsKbVariantDefault: "Estándar"
    readonly property string settingsKbToggleLabel: "Atajo de conmutación"
    readonly property string settingsKbToggleNone: "Ninguno"
    readonly property string settingsKbToggleAltShift: "Alt + Shift"
    readonly property string settingsKbToggleWinSpace: "Super + Espacio"
    readonly property string settingsKbToggleCaps: "Bloq Mayús"
    readonly property string settingsKbRepeatDelayLabel: "Retardo de repetición"
    readonly property string settingsKbRepeatRateLabel: "Tasa de repetición"
    readonly property string settingsKbTestPlaceholder: "Probá escribir acá para verificar la distribución y repetición..."
    readonly property string settingsSectionMouse: "Mouse y puntero"
    readonly property string settingsMouseSensLabel: "Sensibilidad"
    readonly property string settingsMouseAccelLabel: "Perfil de aceleración"
    readonly property string settingsMouseAccelFlat: "Plana"
    readonly property string settingsMouseAccelAdaptive: "Adaptativa"
    readonly property string settingsMouseNatScrollLabel: "Desplazamiento natural"
    readonly property string settingsMouseLeftHandedLabel: "Modo para zurdos"
    readonly property string settingsSectionTouchpad: "Touchpad"
    readonly property string settingsTpEnabledLabel: "Habilitar touchpad"
    readonly property string settingsTpTapLabel: "Tocar para hacer clic"
    readonly property string settingsTpDwtLabel: "Desactivar al escribir"
    readonly property string settingsInputValidationFallback: "No se pudo validar config.toml"

    // Settings — Bar & Weather tab
    readonly property string settingsSectionWeather: "Clima (Open-Meteo)"
    readonly property string settingsCitySearchLabel: "Ciudad"
    readonly property string settingsCitySearchPlaceholder: "Buscar ciudad..."
    readonly property string settingsCitySearching: "Buscando ciudades..."
    readonly property string settingsCityNoResults: "Sin resultados"
    readonly property string settingsWeatherUnitLabel: "Unidad de temperatura"
    readonly property string settingsWeatherRefreshLabel: "Actualización pasiva"
    readonly property string settingsSectionBar: "Isla Central y notificaciones"
    readonly property string settingsClockFormatLabel: "Formato de reloj"
    readonly property string settingsShowActiveWinLabel: "Mostrar Ventana activa en la isla"
    readonly property string settingsShowActiveWinDesc: "Ícono + nombre en negrita (título al hover)"
    readonly property string settingsTrayLimitLabel: "Límite visible en bandeja"
    readonly property string settingsToastDurationLabel: "Duración de notificaciones"

    // Settings — Display tab (Phase 4)
    readonly property string settingsDisplayRevertTitle: "¿Se ve bien este ajuste de pantalla?"
    readonly property string settingsDisplayRevertSubtitle: "¿Querés aplicarlo de manera definitiva? Revirtiendo en"
    readonly property string settingsDisplayRevertBtn: "Revertir"
    readonly property string settingsDisplayKeepBtn: "Conservar"
    readonly property string settingsDisplayRevertedToast: "Configuración de pantalla revertida"
    readonly property string settingsSectionOutput: "Salida detectada y modo"
    readonly property string settingsDisplayResLabel: "Resolución"
    readonly property string settingsDisplayHzLabel: "Tasa de refresco"
    readonly property string settingsDisplayScaleLabel: "Escala de salida"
    readonly property string settingsDisplayTransformLabel: "Rotación"
    readonly property string settingsDisplayTransformNormal: "Normal"
    readonly property string settingsSectionColorSync: "Color y sincronización"
    readonly property string settingsDisplayVrrLabel: "VRR (Adaptive Sync)"
    readonly property string settingsDisplayVrrOff: "Desactivado"
    readonly property string settingsDisplayVrrFullscreen: "Pantalla completa"
    readonly property string settingsDisplayVrrAlways: "Siempre"
    readonly property string settingsDisplayHdrLabel: "HDR (Alto rango dinámico)"
    readonly property string settingsDisplayHdrDesc: "Habilita el ajuste de brillo blanco SDR"
    readonly property string settingsDisplaySdrWhiteLabel: "Nivel blanco SDR (sdr_white)"

    // Settings — Shortcuts & Autostart tab (Phase 4)
    readonly property string settingsSectionKeybinds: "Atajos de Umbriel"
    readonly property string settingsKbFilterPlaceholder: "Filtrar atajo..."
    readonly property string settingsKbNewBtn: "Nuevo"
    readonly property string settingsKbEditBtn: "Editar"
    readonly property string settingsKbDeleteBtn: "Eliminar"
    readonly property string settingsKbSaveBtn: "Guardar"
    readonly property string settingsKbClearBtn: "Limpiar"
    readonly property string settingsKbRecordPrompt: "Presioná una combinación… · Esc para cancelar"
    readonly property string settingsKbActionPlaceholder: "Acción o comando (ej. spawn kitty)..."
    readonly property string settingsKbConflictInlinePrefix: "Atajo en uso por:"
    readonly property string settingsKbConflictInlineSuffix: "Presioná otra combinación."
    readonly property string settingsKbXkbConflictPrefix: "Cambio de distribución XKB"
    readonly property string settingsSectionAutostart: "Inicio automático"
    readonly property string settingsAutostartAddBtn: "Agregar comando"
    readonly property string settingsAutostartPlaceholder: "Comando al iniciar sesión (ej. wl-paste ...)"
    readonly property string networkTitle: "Red"
    readonly property string networkWifiListHeader: "Redes Wi-Fi"
    readonly property string networkWifiDisabled: "Wi-Fi desactivado"
    readonly property string networkEthernet: "Cable"
    readonly property string networkWifi: "Wi-Fi"
    readonly property string networkDisconnected: "Sin conexión"
    readonly property string networkScanning: "Buscando..."
    readonly property string networkConnect: "Conectar"
    readonly property string networkDisconnect: "Desconectar"
    readonly property string networkPasswordPlaceholder: "Contraseña de la red"
    readonly property string networkNoWifi: "No se encontraron redes"
    readonly property string networkUnavailable: "NetworkManager no disponible"

    readonly property string bluetoothTitle: "Bluetooth"
    readonly property string bluetoothDevicesHeader: "Dispositivos"
    readonly property string bluetoothConnected: "Conectado"
    readonly property string bluetoothPaired: "Emparejado"
    readonly property string bluetoothDisabled: "Bluetooth desactivado"
    readonly property string bluetoothShowUnnamed: "Mostrar sin nombre"
    readonly property string bluetoothHideUnnamed: "Ocultar sin nombre"
    readonly property string bluetoothOn: "Activo"
    readonly property string bluetoothOff: "Apagado"
    readonly property string bluetoothScanning: "Buscando..."
    readonly property string bluetoothDisconnect: "Desconectar"
    readonly property string bluetoothEmpty: "Sin dispositivos"
    readonly property string bluetoothUnavailable: "Bluetooth no disponible"

    // Session and power
    readonly property string sessionLock: "Bloquear"
    readonly property string sessionSuspend: "Suspender"
    readonly property string sessionReboot: "Reiniciar"
    readonly property string sessionShutdown: "Apagar"
    readonly property string sessionConfirm: "¿Confirmar?"
    readonly property string sessionCancel: "Cancelar"
    readonly property string sessionConfirmAction: "Confirmar"
    readonly property string sessionConfirmReboot: "¿Reiniciar el equipo?"
    readonly property string sessionConfirmShutdown: "¿Apagar el equipo?"

    // Screen capture (Snipping tool)
    readonly property string captureModeArea: "Área"
    readonly property string captureModeWindow: "Ventana"
    readonly property string captureModeScreen: "Pantalla"
    readonly property string captureCopyShort: "Copiar"
    readonly property string captureSaveShort: "Guardar"
    readonly property string captureAppName: "Capturas"
    readonly property string captureReadyTitle: "Captura lista"
    readonly property string captureCopiedBody: "Copiada al portapapeles"
    readonly property string captureSavedBody: "Guardada en Capturas (clic para abrir)"
    readonly property string captureBothBody: "Copiada y guardada en Capturas (clic para abrir)"
    readonly property string captureErrorTitle: "Error de captura"
    readonly property string captureMissingGrim: "Instalá grim para capturar la pantalla"
    readonly property string captureFailedBody: "No se pudo completar la captura"
    readonly property string captureCountdownPrefix: "Capturando en"

    // Screen Recorder (CapturePopover & TopBar Island 2)
    readonly property string captureTabShot: "Captura"
    readonly property string captureTabRecord: "Grabar"
    readonly property string recorderQualityLabel: "Calidad"
    readonly property string recorderQualityUltra: "Nativa"
    readonly property string recorderQualityHigh: "1080p"
    readonly property string recorderQualityCompact: "720p"
    readonly property string recorderFpsLabel: "FPS"
    readonly property string recorderFpsMax: "Máx"
    readonly property string recorderAreaLabel: "Área"
    readonly property string recorderAreaScreen: "Pantalla"
    readonly property string recorderAreaRegion: "Región"
    readonly property string recorderAudioLabel: "Audio"
    readonly property string recorderAudioSystem: "Sistema"
    readonly property string recorderAudioMic: "Micrófono"
    readonly property string recorderStartBtn: "Iniciar grabación"
    readonly property string recorderStopBtn: "Detener grabación"
    readonly property string recorderNoSlurpHint: "Instalá slurp para grabar región"
    readonly property string recorderNotifApp: "Grabación"
    readonly property string recorderSavedTitle: "Grabación guardada"
    readonly property string recorderErrorTitle: "Error de grabación"

    // Weather & Calendar
    readonly property string weatherDefaultCity: ""
    readonly property string weatherForecastTitle: "Próximas horas"
    readonly property string weatherFeelsLike: "ST"
    readonly property string weatherLoading: "Actualizando..."
    readonly property string weatherOffline: "Sin conexión al clima"
    readonly property string weatherClear: "Despejado"
    readonly property string weatherPartlyCloudy: "Parcialmente nublado"
    readonly property string weatherCloudy: "Nublado"
    readonly property string weatherFog: "Niebla"
    readonly property string weatherDrizzle: "Llovizna"
    readonly property string weatherRain: "Lluvia"
    readonly property string weatherSnow: "Nieve"
    readonly property string weatherStorm: "Tormenta"
    readonly property string calendarToday: "Hoy"
    readonly property var calendarWeekdays: ["L", "M", "X", "J", "V", "S", "D"]
    readonly property var fullMonths: [
        "Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio",
        "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"
    ]

    // Latin American Spanish calendar labels
    readonly property var weekdays: ["dom", "lun", "mar", "mié", "jue", "vie", "sáb"]
    readonly property var months: [
        "ene", "feb", "mar", "abr", "may", "jun",
        "jul", "ago", "sep", "oct", "nov", "dic"
    ]

    function padTwo(value) {
        return value < 10 ? ("0" + value) : String(value);
    }

    function formatTime(date, use24h) {
        if (!date || isNaN(date.getTime())) {
            return "";
        }
        const h24 = date.getHours();
        const mins = padTwo(date.getMinutes());
        if (use24h === false) {
            const suffix = h24 >= 12 ? " PM" : " AM";
            const h12 = (h24 % 12) === 0 ? 12 : (h24 % 12);
            return h12 + ":" + mins + suffix;
        }
        return padTwo(h24) + ":" + mins;
    }

    function formatShortDate(date) {
        if (!date || isNaN(date.getTime())) {
            return "";
        }
        return weekdays[date.getDay()] + " " + date.getDate() + " " + months[date.getMonth()];
    }

    function formatClock(date) {
        if (!date || isNaN(date.getTime())) {
            return "";
        }
        return formatShortDate(date) + " · " + formatTime(date);
    }
}
