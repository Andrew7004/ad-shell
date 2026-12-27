.pragma library

var ITEMS = [
    // Sistema (Hardware)
    { id: "hw-cpu", title: "Procesador (CPU)", description: "Modelo de CPU, núcleos, hilos y frecuencia máxima", tabId: "system", tabLabel: "Sistema", keywords: "hardware cpu procesador ryzen intel nucleos hilos ghz frecuencia" },
    { id: "hw-gpu", title: "Gráficos (GPU)", description: "Tarjeta gráfica, VRAM total y versión de Mesa", tabId: "system", tabLabel: "Sistema", keywords: "hardware gpu graficos video radeon nvidia intel vram mesa opengl vulkan" },
    { id: "hw-ram", title: "Memoria (RAM)", description: "Memoria total, utilizable y estado de Swap", tabId: "system", tabLabel: "Sistema", keywords: "hardware ram memoria swap gib gb" },
    { id: "hw-board", title: "Placa base y BIOS", description: "Fabricante, modelo de motherboard y versión de BIOS", tabId: "system", tabLabel: "Sistema", keywords: "hardware placa base motherboard bios dmi asus msi gigabyte" },
    { id: "hw-storage", title: "Almacenamiento", description: "Discos físicos NVMe/SATA y uso de partición raíz", tabId: "system", tabLabel: "Sistema", keywords: "hardware disco almacenamiento ssd nvme sata espacio raiz" },
    { id: "hw-display", title: "Pantalla activa", description: "Conector, resolución, tasa de refresco, VRR y HDR", tabId: "system", tabLabel: "Sistema", keywords: "hardware pantalla monitor resolucion hz dp hdmi" },

    // Apariencia
    { id: "app-theme", title: "Tema Claro / Oscuro", description: "Alterna la paleta Cerámica Coral y el tema de aplicaciones del escritorio", tabId: "appearance", tabLabel: "Apariencia", keywords: "tema claro oscuro modo oscuro dark light apariencia colores ceramica coral" },
    { id: "app-motion", title: "Cinética y animaciones", description: "Nivel de animaciones: macOS Spring, Reducidas o Sin animaciones", tabId: "appearance", tabLabel: "Apariencia", keywords: "animaciones cinetica spring reducidas sin animaciones movimiento fluidez" },
    { id: "app-gtk", title: "Tema GTK3 / GTK4", description: "Sincronización de tema GTK y esquema de color en apps", tabId: "appearance", tabLabel: "Apariencia", keywords: "gtk gtk3 gtk4 tema aplicaciones adwaita firefox" },
    { id: "app-cursor", title: "Pack y tamaño de cursor", description: "Tema de puntero y tamaño (24 px / 32 px)", tabId: "appearance", tabLabel: "Apariencia", keywords: "cursor puntero mouse tamano 24px 32px bibata" },
    { id: "app-qt", title: "Sincronización Qt (qt6ct)", description: "Paleta Cerámica Coral y estilo Fusion/Breeze para apps Qt", tabId: "appearance", tabLabel: "Apariencia", keywords: "qt qt5 qt6 qt6ct fusion breeze paleta ceramica coral" },

    // Tipografía
    { id: "typo-ui", title: "Fuente de interfaz", description: "Familia tipográfica principal de kj-shell, GTK y Qt", tabId: "typography", tabLabel: "Tipografía", keywords: "fuente tipografia letra interfaz ibm plex sans inter" },
    { id: "typo-mono", title: "Fuente monoespaciada", description: "Familia monoespaciada para comandos y bloques técnicos", tabId: "typography", tabLabel: "Tipografía", keywords: "fuente monoespaciada mono codigo jetbrains fira" },
    { id: "typo-scale", title: "Escala tipográfica", description: "Tamaño base de texto (90%, 100%, 110%)", tabId: "typography", tabLabel: "Tipografía", keywords: "escala tamano texto letra 90 100 110 zoom" },
    { id: "typo-render", title: "Renderizado de glifos", description: "Nativo 1:1 (NativeRendering) o Suavizado Qt", tabId: "typography", tabLabel: "Tipografía", keywords: "renderizado glifos antialiasing subpixel nativo qt" },

    // Pantalla
    { id: "disp-res", title: "Resolución de pantalla", description: "Modos de resolución reportados por Umbriel", tabId: "display", tabLabel: "Pantalla", keywords: "resolucion pantalla 2560 1440 1920 1080 qhd monitor" },
    { id: "disp-hz", title: "Tasa de refresco (Hz)", description: "Frecuencia de actualización del monitor", tabId: "display", tabLabel: "Pantalla", keywords: "tasa refresco hz 180 144 120 60 frecuencia fps" },
    { id: "disp-scale", title: "Escala de salida", description: "Factor de escalado HiDPI (1×, 1.25×, 1.5×, 2×)", tabId: "display", tabLabel: "Pantalla", keywords: "escala salida hidpi dpi 1.25 1.5 2x zoom pantalla" },
    { id: "disp-transform", title: "Rotación de pantalla", description: "Orientación Normal, 90°, 180° o 270°", tabId: "display", tabLabel: "Pantalla", keywords: "rotacion transform girar orientacion vertical 90 180 270" },
    { id: "disp-vrr", title: "VRR (Adaptive Sync)", description: "Sincronización adaptativa (Desactivado, Pantalla completa, Siempre)", tabId: "display", tabLabel: "Pantalla", keywords: "vrr adaptive sync freesync gsync tearing" },
    { id: "disp-hdr", title: "HDR (Alto rango dinámico)", description: "Activa HDR y habilita el ajuste de brillo blanco SDR", tabId: "display", tabLabel: "Pantalla", keywords: "hdr alto rango dinamico color brillo" },
    { id: "disp-sdr", title: "Nivel blanco SDR (sdr_white)", description: "Luminancia de referencia SDR en nits (80–400 nits)", tabId: "display", tabLabel: "Pantalla", keywords: "sdr sdr_white nits brillo blanco hdr" },

    // Teclado y entrada
    { id: "inp-layouts", title: "Distribuciones de teclado", description: "Layouts XKB activos (latam, es, us) y orden principal", tabId: "input", tabLabel: "Teclado y entrada", keywords: "teclado distribucion layout xkb latam es us idioma" },
    { id: "inp-variant", title: "Variante de teclado", description: "Variante XKB de la distribución principal (deadtilde, intl, etc.)", tabId: "input", tabLabel: "Teclado y entrada", keywords: "variante teclado deadtilde intl nodeadkeys acentos" },
    { id: "inp-toggle", title: "Atajo de conmutación de idioma", description: "Combinación XKB para alternar layouts (Alt+Shift, Super+Espacio)", tabId: "input", tabLabel: "Teclado y entrada", keywords: "conmutacion idioma cambiar teclado alt shift super espacio" },
    { id: "inp-repeat", title: "Repetición de teclas", description: "Retardo (ms) y tasa de repetición (cps)", tabId: "input", tabLabel: "Teclado y entrada", keywords: "repeticion retardo tasa ms cps teclado velocidad" },
    { id: "inp-mouse-sens", title: "Sensibilidad del mouse", description: "Velocidad del puntero (-1.0 a +1.0)", tabId: "input", tabLabel: "Teclado y entrada", keywords: "mouse raton puntero sensibilidad velocidad dpi" },
    { id: "inp-mouse-accel", title: "Perfil de aceleración del mouse", description: "Curva Plana (flat) o Adaptativa (adaptive)", tabId: "input", tabLabel: "Teclado y entrada", keywords: "mouse aceleracion plana flat adaptativa adaptive" },
    { id: "inp-mouse-scroll", title: "Desplazamiento natural y zurdo", description: "Invertir dirección del scroll y botones para zurdos", tabId: "input", tabLabel: "Teclado y entrada", keywords: "scroll desplazamiento natural rueda zurdo botones mouse" },

    // Barra y clima
    { id: "shell-city", title: "Ciudad del clima", description: "Ubicación Open-Meteo por búsqueda de ciudad", tabId: "shell", tabLabel: "Barra y clima", keywords: "clima ciudad ubicacion open-meteo temperatura" },
    { id: "shell-unit", title: "Unidad de temperatura", description: "Grados Celsius (°C) o Fahrenheit (°F)", tabId: "shell", tabLabel: "Barra y clima", keywords: "celsius fahrenheit unidad temperatura grados clima" },
    { id: "shell-refresh", title: "Actualización pasiva del clima", description: "Intervalo de refresco (15, 30 o 60 min)", tabId: "shell", tabLabel: "Barra y clima", keywords: "actualizacion refresco intervalo clima minutos" },
    { id: "shell-clock", title: "Formato de reloj (24h / 12h)", description: "Reloj de 24 horas o AM/PM en la Isla Central", tabId: "shell", tabLabel: "Barra y clima", keywords: "reloj hora formato 24h 12h am pm barra" },
    { id: "shell-activewin", title: "Ventana activa en la isla", description: "Mostrar u ocultar ícono y nombre de app activa en TopBar", tabId: "shell", tabLabel: "Barra y clima", keywords: "ventana activa barra isla titulo app" },
    { id: "shell-tray", title: "Límite visible en bandeja", description: "Cantidad máxima de íconos visibles en SystemTray (3, 4 o 5)", tabId: "shell", tabLabel: "Barra y clima", keywords: "bandeja systray systemtray iconos barra limite" },
    { id: "shell-toast", title: "Duración de notificaciones", description: "Tiempo visible de los toasts (3s, 5s u 8s)", tabId: "shell", tabLabel: "Barra y clima", keywords: "notificaciones toast duracion segundos alertas" },

    // Atajos e inicio
    { id: "kb-shortcuts", title: "Atajos de Umbriel", description: "Ver, editar, grabar y eliminar combinaciones en [keybinds] (Alt+Tab, Super+E, Super+Shift+R, apps)", tabId: "shortcuts", tabLabel: "Atajos e inicio", keywords: "atajos keybinds shortcuts combinaciones teclas super print alt tab cambiar ventana archivos super+e grabar pantalla video recorder super+shift+r" },
    { id: "kb-autostart", title: "Inicio automático", description: "Comandos ejecutados al iniciar sesión en [general].autostart", tabId: "shortcuts", tabLabel: "Atajos e inicio", keywords: "inicio automatico autostart arranque sesion comandos" }
];

function _norm(str) {
    return String(str || "")
        .toLowerCase()
        .normalize("NFD")
        .replace(/[\u0300-\u036f]/g, "");
}

function search(rawQuery) {
    var clean = _norm(rawQuery).trim();
    if (clean.length === 0) {
        return [];
    }
    var tokens = clean.split(/\s+/);
    var scored = [];
    for (var i = 0; i < ITEMS.length; ++i) {
        var it = ITEMS[i];
        var hayTitle = _norm(it.title);
        var hayDesc = _norm(it.description);
        var hayTab = _norm(it.tabLabel);
        var hayKw = _norm(it.keywords);
        var full = hayTitle + " " + hayDesc + " " + hayTab + " " + hayKw;

        var matchedAll = true;
        var score = 0;
        for (var t = 0; t < tokens.length; ++t) {
            var tok = tokens[t];
            if (full.indexOf(tok) === -1) {
                matchedAll = false;
                break;
            }
            if (hayTitle.indexOf(tok) !== -1) score += 10;
            else if (hayKw.indexOf(tok) !== -1) score += 6;
            else if (hayTab.indexOf(tok) !== -1) score += 4;
            else score += 2;
        }
        if (matchedAll) {
            scored.push({ item: it, score: score });
        }
    }
    scored.sort(function(a, b) { return b.score - a.score; });
    var out = [];
    for (var j = 0; j < scored.length; ++j) {
        out.push(scored[j].item);
    }
    return out;
}
