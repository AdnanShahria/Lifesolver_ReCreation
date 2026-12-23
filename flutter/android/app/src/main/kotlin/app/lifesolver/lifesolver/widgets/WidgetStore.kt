package app.lifesolver.lifesolver.widgets

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.SystemClock
import org.json.JSONArray
import org.json.JSONObject
import java.text.DecimalFormat
import java.util.UUID

/**
 * SharedPreferences-backed, Battery-Saver & Doze-safe state store shared between
 * Flutter MethodChannel, all 6 Home Screen Widgets, QuickWidgetActionActivity,
 * and FocusFloatingOverlayService.
 */
object WidgetStore {
    private const val PREFS = "ls_home_widgets"

    // Finance keys
    const val KEY_CURRENCY = "currency_symbol"
    const val KEY_NET_BALANCE = "net_balance"
    const val KEY_TODAY_INCOME = "today_income"
    const val KEY_TODAY_EXPENSE = "today_expense"
    const val KEY_BUDGET_PCT = "budget_pct"

    // Planner keys
    const val KEY_TODAY_COUNT = "today_count"
    const val KEY_OVERDUE_COUNT = "overdue_count"
    const val KEY_TASKS_JSON = "tasks_json"

    // Focus keys (uses elapsedRealtime for drift-free countdown across Doze/Battery Saver)
    const val KEY_FOCUS_RUNNING = "focus_running"
    const val KEY_FOCUS_PAUSED = "focus_paused"
    const val KEY_FOCUS_DURATION_MS = "focus_duration_ms"
    const val KEY_FOCUS_REMAINING_MS = "focus_remaining_ms"
    const val KEY_FOCUS_END_WALL_MS = "focus_end_wall_ms"
    const val KEY_FOCUS_PRESET_MIN = "focus_preset_min"
    const val KEY_FOCUS_LABEL = "focus_label"

    // Overlay position persistence
    const val KEY_OVERLAY_X = "overlay_x"
    const val KEY_OVERLAY_Y = "overlay_y"

    // Pending actions queue (flushed into Flutter when app opens/resumes)
    const val KEY_PENDING_QUEUE = "pending_queue"

    private val numFmt = DecimalFormat("#,##0.##")

    fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun formatMoney(symbol: String, value: Double): String {
        val absVal = kotlin.math.abs(value)
        return "$symbol${numFmt.format(absVal)}"
    }

    fun getCurrency(ctx: Context): String =
        prefs(ctx).getString(KEY_CURRENCY, "৳") ?: "৳"

    fun getNetBalance(ctx: Context): Double =
        java.lang.Double.longBitsToDouble(prefs(ctx).getLong(KEY_NET_BALANCE, java.lang.Double.doubleToRawLongBits(0.0)))

    fun getTodayIncome(ctx: Context): Double =
        java.lang.Double.longBitsToDouble(prefs(ctx).getLong(KEY_TODAY_INCOME, java.lang.Double.doubleToRawLongBits(0.0)))

    fun getTodayExpense(ctx: Context): Double =
        java.lang.Double.longBitsToDouble(prefs(ctx).getLong(KEY_TODAY_EXPENSE, java.lang.Double.doubleToRawLongBits(0.0)))

    fun getBudgetPct(ctx: Context): Int = prefs(ctx).getInt(KEY_BUDGET_PCT, 0).coerceIn(0, 100)

    fun updateFinanceFromFlutter(
        ctx: Context,
        currencySymbol: String,
        netBalance: Double,
        todayIncome: Double,
        todayExpense: Double,
        budgetPct: Int,
    ) {
        prefs(ctx).edit()
            .putString(KEY_CURRENCY, currencySymbol)
            .putLong(KEY_NET_BALANCE, java.lang.Double.doubleToRawLongBits(netBalance))
            .putLong(KEY_TODAY_INCOME, java.lang.Double.doubleToRawLongBits(todayIncome))
            .putLong(KEY_TODAY_EXPENSE, java.lang.Double.doubleToRawLongBits(todayExpense))
            .putInt(KEY_BUDGET_PCT, budgetPct.coerceIn(0, 100))
            .apply()
        updateAllFinanceWidgets(ctx)
    }

    fun addLocalTransaction(ctx: Context, type: String, amount: Double, note: String) {
        val p = prefs(ctx)
        val bal = getNetBalance(ctx)
        val inc = getTodayIncome(ctx)
        val exp = getTodayExpense(ctx)
        val isIncome = type == "income"
        p.edit()
            .putLong(KEY_NET_BALANCE, java.lang.Double.doubleToRawLongBits(if (isIncome) bal + amount else bal - amount))
            .putLong(KEY_TODAY_INCOME, java.lang.Double.doubleToRawLongBits(if (isIncome) inc + amount else inc))
            .putLong(KEY_TODAY_EXPENSE, java.lang.Double.doubleToRawLongBits(if (isIncome) exp else exp + amount))
            .apply()

        enqueueAction(
            ctx,
            JSONObject()
                .put("id", "w_${UUID.randomUUID()}")
                .put("type", if (isIncome) "add_income" else "add_expense")
                .put("amount", amount)
                .put("note", note.ifBlank { if (isIncome) "Quick Income" else "Quick Expense" })
                .put("createdAt", System.currentTimeMillis()),
        )
        updateAllFinanceWidgets(ctx)
    }

    fun getTasks(ctx: Context): JSONArray {
        val raw = prefs(ctx).getString(KEY_TASKS_JSON, "[]") ?: "[]"
        return try {
            JSONArray(raw)
        } catch (_: Exception) {
            JSONArray()
        }
    }

    fun updatePlannerFromFlutter(ctx: Context, todayCount: Int, overdueCount: Int, tasksJson: String) {
        prefs(ctx).edit()
            .putInt(KEY_TODAY_COUNT, todayCount.coerceAtLeast(0))
            .putInt(KEY_OVERDUE_COUNT, overdueCount.coerceAtLeast(0))
            .putString(KEY_TASKS_JSON, tasksJson)
            .apply()
        updateAllPlannerWidgets(ctx)
    }

    fun addLocalTask(ctx: Context, title: String, priority: String) {
        val arr = getTasks(ctx)
        val localId = "wtask_${UUID.randomUUID()}"
        val item = JSONObject()
            .put("id", localId)
            .put("title", title)
            .put("priority", priority)
        val next = JSONArray()
        next.put(item)
        for (i in 0 until minOf(arr.length(), 7)) {
            next.put(arr.getJSONObject(i))
        }
        val count = prefs(ctx).getInt(KEY_TODAY_COUNT, 0) + 1
        prefs(ctx).edit()
            .putInt(KEY_TODAY_COUNT, count)
            .putString(KEY_TASKS_JSON, next.toString())
            .apply()
        enqueueAction(
            ctx,
            JSONObject()
                .put("id", localId)
                .put("type", "add_task")
                .put("title", title)
                .put("priority", priority)
                .put("createdAt", System.currentTimeMillis()),
        )
        updateAllPlannerWidgets(ctx)
    }

    fun completeLocalTask(ctx: Context, taskId: String) {
        val arr = getTasks(ctx)
        val next = JSONArray()
        var removed = false
        for (i in 0 until arr.length()) {
            val obj = arr.getJSONObject(i)
            if (obj.optString("id") == taskId) {
                removed = true
                continue
            }
            next.put(obj)
        }
        if (!removed) return
        val count = (prefs(ctx).getInt(KEY_TODAY_COUNT, 0) - 1).coerceAtLeast(0)
        prefs(ctx).edit()
            .putInt(KEY_TODAY_COUNT, count)
            .putString(KEY_TASKS_JSON, next.toString())
            .apply()
        enqueueAction(
            ctx,
            JSONObject()
                .put("id", "w_${UUID.randomUUID()}")
                .put("type", "complete_task")
                .put("taskId", taskId)
                .put("createdAt", System.currentTimeMillis()),
        )
        updateAllPlannerWidgets(ctx)
    }

    // ── Focus State (Battery-Saver safe using wall-clock endTimeMs) ──────────
    fun getFocusPresetMin(ctx: Context): Int = prefs(ctx).getInt(KEY_FOCUS_PRESET_MIN, 25).coerceIn(1, 180)
    fun isFocusRunning(ctx: Context): Boolean = prefs(ctx).getBoolean(KEY_FOCUS_RUNNING, false)
    fun isFocusPaused(ctx: Context): Boolean = prefs(ctx).getBoolean(KEY_FOCUS_PAUSED, false)

    fun getFocusRemainingMs(ctx: Context): Long {
        val p = prefs(ctx)
        return if (p.getBoolean(KEY_FOCUS_RUNNING, false)) {
            val endWall = p.getLong(KEY_FOCUS_END_WALL_MS, 0L)
            (endWall - System.currentTimeMillis()).coerceAtLeast(0L)
        } else {
            val saved = p.getLong(KEY_FOCUS_REMAINING_MS, -1L)
            if (saved >= 0L) saved else getFocusPresetMin(ctx) * 60_000L
        }
    }

    fun getChronometerBase(ctx: Context): Long {
        return SystemClock.elapsedRealtime() + getFocusRemainingMs(ctx)
    }

    fun setFocusPreset(ctx: Context, minutes: Int) {
        val clamped = minutes.coerceIn(1, 180)
        val ms = clamped * 60_000L
        prefs(ctx).edit()
            .putInt(KEY_FOCUS_PRESET_MIN, clamped)
            .putBoolean(KEY_FOCUS_RUNNING, false)
            .putBoolean(KEY_FOCUS_PAUSED, false)
            .putLong(KEY_FOCUS_DURATION_MS, ms)
            .putLong(KEY_FOCUS_REMAINING_MS, ms)
            .putLong(KEY_FOCUS_END_WALL_MS, 0L)
            .apply()
        updateAllFocusWidgets(ctx)
    }

    fun startOrResumeFocus(ctx: Context, minutesOverride: Int? = null, label: String? = null) {
        val p = prefs(ctx)
        val rem = if (minutesOverride != null) {
            minutesOverride.coerceIn(1, 180) * 60_000L
        } else if (p.getBoolean(KEY_FOCUS_PAUSED, false)) {
            p.getLong(KEY_FOCUS_REMAINING_MS, getFocusPresetMin(ctx) * 60_000L).coerceAtLeast(1000L)
        } else {
            getFocusPresetMin(ctx) * 60_000L
        }
        val duration = if (minutesOverride != null) rem else p.getLong(KEY_FOCUS_DURATION_MS, rem)
        p.edit()
            .putBoolean(KEY_FOCUS_RUNNING, true)
            .putBoolean(KEY_FOCUS_PAUSED, false)
            .putLong(KEY_FOCUS_DURATION_MS, duration)
            .putLong(KEY_FOCUS_REMAINING_MS, rem)
            .putLong(KEY_FOCUS_END_WALL_MS, System.currentTimeMillis() + rem)
            .putString(KEY_FOCUS_LABEL, label ?: p.getString(KEY_FOCUS_LABEL, "Focus Session"))
            .apply()
        updateAllFocusWidgets(ctx)
    }

    fun pauseFocus(ctx: Context) {
        val rem = getFocusRemainingMs(ctx)
        prefs(ctx).edit()
            .putBoolean(KEY_FOCUS_RUNNING, false)
            .putBoolean(KEY_FOCUS_PAUSED, true)
            .putLong(KEY_FOCUS_REMAINING_MS, rem)
            .putLong(KEY_FOCUS_END_WALL_MS, 0L)
            .apply()
        updateAllFocusWidgets(ctx)
    }

    fun stopAndSaveFocus(ctx: Context) {
        val p = prefs(ctx)
        val durationMs = p.getLong(KEY_FOCUS_DURATION_MS, getFocusPresetMin(ctx) * 60_000L)
        val remMs = getFocusRemainingMs(ctx)
        val elapsedSec = ((durationMs - remMs) / 1000L).coerceAtLeast(0L)
        val label = p.getString(KEY_FOCUS_LABEL, "Focus Session") ?: "Focus Session"
        if (elapsedSec >= 30L) {
            enqueueAction(
                ctx,
                JSONObject()
                    .put("id", "wfoc_${UUID.randomUUID()}")
                    .put("type", "save_focus_session")
                    .put("durationSeconds", elapsedSec)
                    .put("label", label)
                    .put("createdAt", System.currentTimeMillis()),
            )
        }
        val resetMs = getFocusPresetMin(ctx) * 60_000L
        p.edit()
            .putBoolean(KEY_FOCUS_RUNNING, false)
            .putBoolean(KEY_FOCUS_PAUSED, false)
            .putLong(KEY_FOCUS_DURATION_MS, resetMs)
            .putLong(KEY_FOCUS_REMAINING_MS, resetMs)
            .putLong(KEY_FOCUS_END_WALL_MS, 0L)
            .apply()
        updateAllFocusWidgets(ctx)
    }

    private fun enqueueAction(ctx: Context, action: JSONObject) {
        val raw = prefs(ctx).getString(KEY_PENDING_QUEUE, "[]") ?: "[]"
        val arr = try {
            JSONArray(raw)
        } catch (_: Exception) {
            JSONArray()
        }
        arr.put(action)
        prefs(ctx).edit().putString(KEY_PENDING_QUEUE, arr.toString()).apply()
    }

    fun consumePendingActionsJson(ctx: Context): String {
        val raw = prefs(ctx).getString(KEY_PENDING_QUEUE, "[]") ?: "[]"
        prefs(ctx).edit().putString(KEY_PENDING_QUEUE, "[]").apply()
        return raw
    }

    fun updateAllWidgets(ctx: Context) {
        updateAllFinanceWidgets(ctx)
        updateAllPlannerWidgets(ctx)
        updateAllFocusWidgets(ctx)
    }

    fun updateAllFinanceWidgets(ctx: Context) {
        val mgr = AppWidgetManager.getInstance(ctx)
        broadcastUpdate(ctx, mgr, FinanceOverviewWidgetProvider::class.java)
        broadcastUpdate(ctx, mgr, FinanceExpenseWidgetProvider::class.java)
        broadcastUpdate(ctx, mgr, FinanceIncomeWidgetProvider::class.java)
    }

    fun updateAllPlannerWidgets(ctx: Context) {
        val mgr = AppWidgetManager.getInstance(ctx)
        broadcastUpdate(ctx, mgr, PlannerTasksWidgetProvider::class.java)
    }

    fun updateAllFocusWidgets(ctx: Context) {
        val mgr = AppWidgetManager.getInstance(ctx)
        broadcastUpdate(ctx, mgr, FocusTimerWidgetProvider::class.java)
        broadcastUpdate(ctx, mgr, FocusMinimalWidgetProvider::class.java)
    }

    private fun broadcastUpdate(ctx: Context, mgr: AppWidgetManager, cls: Class<*>) {
        val ids = mgr.getAppWidgetIds(ComponentName(ctx, cls))
        if (ids.isEmpty()) return
        val intent = Intent(ctx, cls).apply {
            action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
        }
        ctx.sendBroadcast(intent)
    }
}
