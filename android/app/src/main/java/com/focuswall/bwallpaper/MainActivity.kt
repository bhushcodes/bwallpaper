package com.focuswall.bwallpaper

import android.app.WallpaperManager
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.focuswall.bwallpaper.usage.AppUsageRepository
import com.focuswall.bwallpaper.wallpaper.FocusWallpaperService
import com.focuswall.bwallpaper.widgets.*
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            val context = LocalContext.current
            val colorScheme = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                dynamicDarkColorScheme(context)
            } else {
                darkColorScheme(
                    background = Color(0xFF0A0B0D),
                    surface = Color(0xFF141519),
                    surfaceContainer = Color(0xFF121317),
                    surfaceContainerHigh = Color(0xFF181A20),
                    primary = Color.White,
                    onPrimary = Color.Black,
                    onBackground = Color(0xFFF4F4F6),
                    onSurface = Color(0xFFF4F4F6),
                    outlineVariant = Color(0x2EFFFFFF)
                )
            }
            MaterialTheme(colorScheme = colorScheme) {
                BWallpaperAndroidApp()
            }
        }
    }
}

private enum class AndroidWidgetKind(
    val label: String,
    val providerClass: Class<out AppWidgetProvider>
) {
    CLOCK("Digital Clock", ClockHomeWidgetProvider::class.java),
    POMODORO("Pomodoro Timer", PomodoroHomeWidgetProvider::class.java),
    TODO("To-Do List", TodoHomeWidgetProvider::class.java),
    APP_USAGE("App Usage", AppUsageHomeWidgetProvider::class.java),
    INTENTION("Focus Intention", IntentionHomeWidgetProvider::class.java),
    SCRATCHPAD("Quick Scratchpad", ScratchpadHomeWidgetProvider::class.java),
    COUNTDOWN("Deadline Countdown", CountdownHomeWidgetProvider::class.java),
    BREATHING("Breathing Pacer", BreathingHomeWidgetProvider::class.java),
    BATTERY("Battery & Power", BatteryHomeWidgetProvider::class.java)
}

private data class AndroidTodo(
    val id: Long,
    val title: String,
    val done: Boolean
)

@Composable
fun BWallpaperAndroidApp() {
    val context = LocalContext.current
    var selectedTab by remember { mutableIntStateOf(0) }
    val tabs = listOf("Widgets", "Wallpaper", "Usage")
    val snackbarHostState = remember { SnackbarHostState() }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        snackbarHost = { SnackbarHost(snackbarHostState) },
        bottomBar = {
            NavigationBar(containerColor = MaterialTheme.colorScheme.surfaceContainer) {
                tabs.forEachIndexed { idx, title ->
                    NavigationBarItem(
                        selected = selectedTab == idx,
                        onClick = { selectedTab = idx },
                        label = { Text(title, maxLines = 1, softWrap = false) },
                        icon = {}
                    )
                }
            }
        }
    ) { padding ->
        Box(modifier = Modifier.fillMaxSize().padding(padding).padding(horizontal = 16.dp, vertical = 12.dp)) {
            when (selectedTab) {
                0 -> WidgetsDashboard(snackbarHostState)
                1 -> WallpaperScreen(
                    onSetLiveWallpaper = {
                        val intent = Intent(WallpaperManager.ACTION_CHANGE_LIVE_WALLPAPER).apply {
                            putExtra(
                                WallpaperManager.EXTRA_LIVE_WALLPAPER_COMPONENT,
                                ComponentName(context, FocusWallpaperService::class.java)
                            )
                        }
                        context.startActivity(intent)
                    }
                )
                2 -> UsageScreen()
            }
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun WidgetsDashboard(snackbarHostState: SnackbarHostState) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val prefs = remember { context.getSharedPreferences("bwallpaper_prefs", Context.MODE_PRIVATE) }

    fun pinToHome(kind: AndroidWidgetKind) {
        val mgr = AppWidgetManager.getInstance(context)
        val provider = ComponentName(context, kind.providerClass)
        if (mgr.isRequestPinAppWidgetSupported) {
            mgr.requestPinAppWidget(provider, null, null)
        } else {
            scope.launch {
                snackbarHostState.showSnackbar("Long-press your Home Screen → Widgets → bwallpaper to add ${kind.label}.")
            }
        }
    }

    var showCustomize by remember { mutableStateOf(false) }
    val visibleWidgets = remember {
        mutableStateMapOf<AndroidWidgetKind, Boolean>().apply {
            AndroidWidgetKind.entries.forEach { kind ->
                put(kind, prefs.getBoolean("vis_${kind.name}", true))
            }
        }
    }

    var nowMs by remember { mutableLongStateOf(System.currentTimeMillis()) }
    LaunchedEffect(Unit) {
        while (true) {
            nowMs = System.currentTimeMillis()
            delay(1000)
        }
    }

    var phaseMinutes by remember { mutableIntStateOf(25) }
    var remainingSeconds by remember { mutableIntStateOf(25 * 60) }
    var isRunning by remember { mutableStateOf(false) }
    var soundEnabled by remember { mutableStateOf(prefs.getBoolean("pomo_sound", true)) }
    val tone = remember { ToneGenerator(AudioManager.STREAM_NOTIFICATION, 60) }

    LaunchedEffect(isRunning) {
        while (isRunning && remainingSeconds > 0) {
            delay(1000)
            remainingSeconds -= 1
            if (remainingSeconds == 0) {
                isRunning = false
                if (soundEnabled) tone.startTone(ToneGenerator.TONE_PROP_BEEP2, 300)
            }
        }
    }

    var intention by remember { mutableStateOf(prefs.getString("intention", "Deep focus on one priority") ?: "") }
    var scratchpad by remember { mutableStateOf(prefs.getString("scratchpad", "") ?: "") }
    var countdownTitle by remember { mutableStateOf(prefs.getString("countdown_title", "Milestone") ?: "Milestone") }
    var countdownDays by remember { mutableIntStateOf(prefs.getInt("countdown_days", 7)) }
    var newTodo by remember { mutableStateOf("") }
    var hideDone by remember { mutableStateOf(false) }
    val todos = remember {
        mutableStateListOf<AndroidTodo>().apply {
            val raw = prefs.getString("todos_json", null)
            if (raw != null) {
                runCatching {
                    val arr = JSONArray(raw)
                    for (i in 0 until arr.length()) {
                        val obj = arr.getJSONObject(i)
                        add(AndroidTodo(obj.getLong("id"), obj.getString("title"), obj.getBoolean("done")))
                    }
                }
            } else {
                add(AndroidTodo(1L, "Review focus plan", false))
                add(AndroidTodo(2L, "25m deep work", false))
            }
        }
    }

    fun saveTodos() {
        val arr = JSONArray()
        todos.forEach { t ->
            arr.put(JSONObject().apply {
                put("id", t.id)
                put("title", t.title)
                put("done", t.done)
            })
        }
        prefs.edit().putString("todos_json", arr.toString()).apply()
        AllHomeWidgetsUpdater.updateAll(context)
    }

    var breathingActive by remember { mutableStateOf(false) }
    var breathElapsedMs by remember { mutableLongStateOf(0L) }
    LaunchedEffect(breathingActive) {
        val start = System.currentTimeMillis()
        while (breathingActive) {
            breathElapsedMs = System.currentTimeMillis() - start
            delay(50)
        }
        breathElapsedMs = 0L
    }

    val bm = context.getSystemService(BatteryManager::class.java)
    val batteryPct = bm?.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY) ?: 100
    val isCharging = bm?.isCharging ?: false

    LazyColumn(
        verticalArrangement = Arrangement.spacedBy(12.dp),
        contentPadding = PaddingValues(bottom = 16.dp)
    ) {
        item {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        "Focus Widgets",
                        fontSize = 22.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = MaterialTheme.colorScheme.onBackground
                    )
                    Text(
                        "Tap 'Add to Home' on any widget to pin it to your Home Screen.",
                        fontSize = 12.sp,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
                Spacer(Modifier.width(8.dp))
                OutlinedButton(
                    onClick = { showCustomize = !showCustomize },
                    contentPadding = PaddingValues(horizontal = 12.dp, vertical = 6.dp)
                ) {
                    Text(if (showCustomize) "Done" else "Customize", maxLines = 1, softWrap = false)
                }
            }
        }

        if (showCustomize) {
            item {
                MonochromeCard("SHOW / HIDE & PIN TO HOME SCREEN") {
                    AndroidWidgetKind.entries.forEach { kind ->
                        val checked = visibleWidgets[kind] ?: true
                        Row(
                            modifier = Modifier.fillMaxWidth().padding(vertical = 2.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(
                                kind.label,
                                fontSize = 13.sp,
                                color = MaterialTheme.colorScheme.onSurface,
                                modifier = Modifier.weight(1f),
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                            TextButton(onClick = { pinToHome(kind) }) {
                                Text("Pin", fontSize = 12.sp, maxLines = 1)
                            }
                            Switch(
                                checked = checked,
                                onCheckedChange = { v ->
                                    visibleWidgets[kind] = v
                                    prefs.edit().putBoolean("vis_${kind.name}", v).apply()
                                }
                            )
                        }
                    }
                }
            }
        }

        if (visibleWidgets[AndroidWidgetKind.CLOCK] == true) {
            item {
                MonochromeCard("DIGITAL CLOCK", onPin = { pinToHome(AndroidWidgetKind.CLOCK) }) {
                    val timeStr = remember(nowMs) { SimpleDateFormat("HH:mm", Locale.getDefault()).format(Date(nowMs)) }
                    val dateStr = remember(nowMs) { SimpleDateFormat("EEE, MMM d", Locale.getDefault()).format(Date(nowMs)) }
                    Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.fillMaxWidth()) {
                        Text(
                            timeStr,
                            fontSize = 44.sp,
                            fontFamily = FontFamily.Monospace,
                            fontWeight = FontWeight.Light,
                            color = MaterialTheme.colorScheme.onSurface
                        )
                        Text(dateStr, fontSize = 13.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
            }
        }

        if (visibleWidgets[AndroidWidgetKind.POMODORO] == true) {
            item {
                MonochromeCard("POMODORO TIMER", onPin = { pinToHome(AndroidWidgetKind.POMODORO) }) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.fillMaxWidth()) {
                        FlowRow(
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            listOf(25 to "Focus", 5 to "Short", 15 to "Long").forEach { (mins, label) ->
                                val selected = phaseMinutes == mins
                                FilledTonalButton(
                                    onClick = {
                                        isRunning = false
                                        phaseMinutes = mins
                                        remainingSeconds = mins * 60
                                    },
                                    colors = ButtonDefaults.filledTonalButtonColors(
                                        containerColor = if (selected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.surfaceVariant,
                                        contentColor = if (selected) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.onSurfaceVariant
                                    ),
                                    contentPadding = PaddingValues(horizontal = 14.dp, vertical = 6.dp)
                                ) {
                                    Text(label, fontSize = 12.sp, maxLines = 1, softWrap = false)
                                }
                            }
                        }
                        Spacer(Modifier.height(12.dp))
                        val progress = 1f - (remainingSeconds.toFloat() / (phaseMinutes * 60).coerceAtLeast(1))
                        val trackColor = MaterialTheme.colorScheme.outlineVariant
                        val arcColor = MaterialTheme.colorScheme.primary
                        Box(contentAlignment = Alignment.Center, modifier = Modifier.size(112.dp)) {
                            Canvas(modifier = Modifier.fillMaxSize()) {
                                drawArc(
                                    color = trackColor,
                                    startAngle = 0f,
                                    sweepAngle = 360f,
                                    useCenter = false,
                                    style = Stroke(width = 7f)
                                )
                                drawArc(
                                    color = arcColor,
                                    startAngle = -90f,
                                    sweepAngle = 360f * progress,
                                    useCenter = false,
                                    style = Stroke(width = 7f, cap = StrokeCap.Round)
                                )
                            }
                            Text(
                                String.format("%02d:%02d", remainingSeconds / 60, remainingSeconds % 60),
                                fontSize = 24.sp,
                                fontFamily = FontFamily.Monospace,
                                fontWeight = FontWeight.Light,
                                color = MaterialTheme.colorScheme.onSurface
                            )
                        }
                        Spacer(Modifier.height(12.dp))
                        FlowRow(
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            Button(
                                onClick = {
                                    isRunning = !isRunning
                                    if (soundEnabled) tone.startTone(ToneGenerator.TONE_PROP_BEEP, 120)
                                },
                                contentPadding = PaddingValues(horizontal = 16.dp, vertical = 8.dp)
                            ) {
                                Text(if (isRunning) "Pause" else "Start", maxLines = 1, softWrap = false)
                            }
                            OutlinedButton(
                                onClick = {
                                    isRunning = false
                                    remainingSeconds = phaseMinutes * 60
                                },
                                contentPadding = PaddingValues(horizontal = 14.dp, vertical = 8.dp)
                            ) {
                                Text("Reset", maxLines = 1, softWrap = false)
                            }
                            OutlinedButton(
                                onClick = {
                                    soundEnabled = !soundEnabled
                                    prefs.edit().putBoolean("pomo_sound", soundEnabled).apply()
                                },
                                contentPadding = PaddingValues(horizontal = 14.dp, vertical = 8.dp)
                            ) {
                                Text(if (soundEnabled) "Sound" else "Muted", maxLines = 1, softWrap = false)
                            }
                        }
                    }
                }
            }
        }

        if (visibleWidgets[AndroidWidgetKind.INTENTION] == true) {
            item {
                MonochromeCard("FOCUS INTENTION", onPin = { pinToHome(AndroidWidgetKind.INTENTION) }) {
                    OutlinedTextField(
                        value = intention,
                        onValueChange = {
                            intention = it
                            prefs.edit().putString("intention", it).apply()
                            AllHomeWidgetsUpdater.updateAll(context)
                        },
                        modifier = Modifier.fillMaxWidth(),
                        singleLine = true
                    )
                }
            }
        }

        if (visibleWidgets[AndroidWidgetKind.TODO] == true) {
            item {
                val pending = todos.count { !it.done }
                MonochromeCard("TO-DO · $pending PENDING", onPin = { pinToHome(AndroidWidgetKind.TODO) }) {
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        OutlinedTextField(
                            value = newTodo,
                            onValueChange = { newTodo = it },
                            placeholder = { Text("Add task...") },
                            modifier = Modifier.weight(1f),
                            singleLine = true
                        )
                        Button(onClick = {
                            val trimmed = newTodo.trim()
                            if (trimmed.isNotEmpty()) {
                                todos.add(0, AndroidTodo(System.currentTimeMillis(), trimmed, false))
                                newTodo = ""
                                saveTodos()
                            }
                        }) { Text("+") }
                    }
                    Spacer(Modifier.height(8.dp))
                    val shown = if (hideDone) todos.filter { !it.done } else todos
                    shown.forEach { item ->
                        Row(
                            modifier = Modifier.fillMaxWidth().padding(vertical = 2.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.weight(1f)) {
                                Checkbox(
                                    checked = item.done,
                                    onCheckedChange = { checked ->
                                        val idx = todos.indexOfFirst { it.id == item.id }
                                        if (idx >= 0) {
                                            todos[idx] = item.copy(done = checked)
                                            saveTodos()
                                        }
                                    }
                                )
                                Text(
                                    item.title,
                                    fontSize = 14.sp,
                                    textDecoration = if (item.done) TextDecoration.LineThrough else TextDecoration.None,
                                    color = if (item.done) MaterialTheme.colorScheme.onSurfaceVariant else MaterialTheme.colorScheme.onSurface,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                            TextButton(onClick = {
                                todos.removeAll { it.id == item.id }
                                saveTodos()
                            }) { Text("✕", fontSize = 13.sp) }
                        }
                    }
                    if (todos.any { it.done }) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            TextButton(onClick = { hideDone = !hideDone }) {
                                Text(if (hideDone) "Show Done" else "Hide Done", fontSize = 12.sp)
                            }
                            TextButton(onClick = {
                                todos.removeAll { it.done }
                                saveTodos()
                            }) {
                                Text("Clear Done", fontSize = 12.sp)
                            }
                        }
                    }
                }
            }
        }

        if (visibleWidgets[AndroidWidgetKind.APP_USAGE] == true) {
            item {
                val hasPerm = AppUsageRepository.hasUsagePermission(context)
                val topApps = remember(hasPerm) {
                    if (hasPerm) AppUsageRepository.queryTodayUsage(context).take(4) else emptyList()
                }
                MonochromeCard("APP USAGE TODAY", onPin = { pinToHome(AndroidWidgetKind.APP_USAGE) }) {
                    if (!hasPerm) {
                        Text(
                            "Usage Access needed to show foreground apps.",
                            fontSize = 13.sp,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                        Spacer(Modifier.height(8.dp))
                        OutlinedButton(onClick = {
                            context.startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                        }) { Text("Grant Usage Access") }
                    } else if (topApps.isEmpty()) {
                        Text(
                            "No foreground usage recorded yet today.",
                            fontSize = 13.sp,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    } else {
                        topApps.forEach { entry ->
                            Row(
                                modifier = Modifier.fillMaxWidth().padding(vertical = 3.dp),
                                horizontalArrangement = Arrangement.SpaceBetween
                            ) {
                                Text(
                                    entry.appName,
                                    fontSize = 13.sp,
                                    color = MaterialTheme.colorScheme.onSurface,
                                    modifier = Modifier.weight(1f),
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                                Text(
                                    "${entry.totalMinutes}m",
                                    fontFamily = FontFamily.Monospace,
                                    fontSize = 13.sp,
                                    color = MaterialTheme.colorScheme.primary
                                )
                            }
                        }
                    }
                }
            }
        }

        if (visibleWidgets[AndroidWidgetKind.SCRATCHPAD] == true) {
            item {
                MonochromeCard("SCRATCHPAD", onPin = { pinToHome(AndroidWidgetKind.SCRATCHPAD) }) {
                    OutlinedTextField(
                        value = scratchpad,
                        onValueChange = {
                            scratchpad = it
                            prefs.edit().putString("scratchpad", it).apply()
                            AllHomeWidgetsUpdater.updateAll(context)
                        },
                        placeholder = { Text("Quick notes...") },
                        modifier = Modifier.fillMaxWidth().heightIn(min = 96.dp)
                    )
                    if (scratchpad.isNotEmpty()) {
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                            TextButton(onClick = {
                                scratchpad = ""
                                prefs.edit().putString("scratchpad", "").apply()
                                AllHomeWidgetsUpdater.updateAll(context)
                            }) { Text("Clear", fontSize = 12.sp) }
                        }
                    }
                }
            }
        }

        if (visibleWidgets[AndroidWidgetKind.COUNTDOWN] == true) {
            item {
                MonochromeCard("DEADLINE COUNTDOWN", onPin = { pinToHome(AndroidWidgetKind.COUNTDOWN) }) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.fillMaxWidth()) {
                        OutlinedTextField(
                            value = countdownTitle,
                            onValueChange = {
                                countdownTitle = it
                                prefs.edit().putString("countdown_title", it).apply()
                                AllHomeWidgetsUpdater.updateAll(context)
                            },
                            singleLine = true,
                            modifier = Modifier.fillMaxWidth()
                        )
                        Spacer(Modifier.height(10.dp))
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            OutlinedButton(onClick = {
                                countdownDays = (countdownDays - 1).coerceAtLeast(0)
                                prefs.edit().putInt("countdown_days", countdownDays).apply()
                                AllHomeWidgetsUpdater.updateAll(context)
                            }) { Text("-") }
                            Text(
                                "${countdownDays}d remaining",
                                fontSize = 20.sp,
                                fontFamily = FontFamily.Monospace,
                                color = MaterialTheme.colorScheme.onSurface
                            )
                            OutlinedButton(onClick = {
                                countdownDays = (countdownDays + 1).coerceAtMost(365)
                                prefs.edit().putInt("countdown_days", countdownDays).apply()
                                AllHomeWidgetsUpdater.updateAll(context)
                            }) { Text("+") }
                        }
                    }
                }
            }
        }

        if (visibleWidgets[AndroidWidgetKind.BREATHING] == true) {
            item {
                val sec = (breathElapsedMs / 1000f) % 16f
                val (label, targetScale) = when {
                    !breathingActive -> "4·4·4·4" to 0.75f
                    sec < 4f -> "Inhale" to (0.65f + 0.35f * (sec / 4f))
                    sec < 8f -> "Hold" to 1.0f
                    sec < 12f -> "Exhale" to (1.0f - 0.35f * ((sec - 8f) / 4f))
                    else -> "Hold" to 0.65f
                }
                val animScale by animateFloatAsState(targetValue = targetScale, label = "breath")
                MonochromeCard("BREATHING PACER", onPin = { pinToHome(AndroidWidgetKind.BREATHING) }) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.fillMaxWidth()) {
                        Box(
                            contentAlignment = Alignment.Center,
                            modifier = Modifier
                                .size(96.dp)
                                .border(1.5.dp, MaterialTheme.colorScheme.outlineVariant, CircleShape)
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(74.dp)
                                    .scale(animScale)
                                    .background(MaterialTheme.colorScheme.primary.copy(alpha = 0.24f), CircleShape)
                            )
                            Text(
                                label,
                                fontSize = 13.sp,
                                fontFamily = FontFamily.Monospace,
                                color = MaterialTheme.colorScheme.onSurface
                            )
                        }
                        Spacer(Modifier.height(10.dp))
                        Button(onClick = { breathingActive = !breathingActive }) {
                            Text(if (breathingActive) "Stop" else "Start Break", maxLines = 1, softWrap = false)
                        }
                    }
                }
            }
        }

        if (visibleWidgets[AndroidWidgetKind.BATTERY] == true) {
            item {
                MonochromeCard("POWER", onPin = { pinToHome(AndroidWidgetKind.BATTERY) }) {
                    Text(
                        "Battery: $batteryPct% · ${if (isCharging) "Charging" else "On Battery"}",
                        fontFamily = FontFamily.Monospace,
                        fontSize = 14.sp,
                        color = MaterialTheme.colorScheme.onSurface,
                        modifier = Modifier.fillMaxWidth()
                    )
                }
            }
        }
    }
}

@Composable
fun WallpaperScreen(onSetLiveWallpaper: () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Text("Wallpaper", fontSize = 22.sp, fontWeight = FontWeight.SemiBold, color = MaterialTheme.colorScheme.onBackground)
        Text(
            "Apply the minimal monochrome FocusWallpaperService to your Android home & lock screen.",
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            fontSize = 13.sp
        )
        Button(onClick = onSetLiveWallpaper) {
            Text("Set Live Focus Wallpaper")
        }
    }
}

@Composable
fun UsageScreen() {
    val context = LocalContext.current
    val hasPerm = remember { mutableStateOf(AppUsageRepository.hasUsagePermission(context)) }
    val entries = remember { mutableStateOf(AppUsageRepository.queryTodayUsage(context)) }

    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text("App Usage Today", fontSize = 22.sp, fontWeight = FontWeight.SemiBold, color = MaterialTheme.colorScheme.onBackground)
        if (!hasPerm.value) {
            Text(
                "Grant Usage Access in Android Settings to view foreground app durations.",
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                fontSize = 13.sp
            )
            Button(onClick = {
                context.startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
            }) {
                Text("Open Usage Access Settings")
            }
        } else {
            LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                items(entries.value) { entry ->
                    MonochromeCard(entry.appName) {
                        Text(
                            "${entry.totalMinutes}m today",
                            fontFamily = FontFamily.Monospace,
                            color = MaterialTheme.colorScheme.onSurface
                        )
                    }
                }
            }
        }
    }
}

@Composable
fun MonochromeCard(
    title: String,
    onPin: (() -> Unit)? = null,
    content: @Composable ColumnScope.() -> Unit
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(MaterialTheme.colorScheme.surfaceContainerHigh, RoundedCornerShape(16.dp))
            .border(1.dp, MaterialTheme.colorScheme.outlineVariant, RoundedCornerShape(16.dp))
            .padding(14.dp)
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                title,
                fontSize = 11.sp,
                fontWeight = FontWeight.SemiBold,
                letterSpacing = 1.0.sp,
                color = MaterialTheme.colorScheme.primary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f)
            )
            if (onPin != null) {
                TextButton(
                    onClick = onPin,
                    contentPadding = PaddingValues(horizontal = 8.dp, vertical = 2.dp),
                    modifier = Modifier.height(28.dp)
                ) {
                    Text("Add to Home", fontSize = 11.sp, maxLines = 1, softWrap = false)
                }
            }
        }
        Spacer(Modifier.height(8.dp))
        content()
    }
}
