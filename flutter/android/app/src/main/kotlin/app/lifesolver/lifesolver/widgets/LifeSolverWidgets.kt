package app.lifesolver.lifesolver.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.View
import android.widget.RemoteViews
import app.lifesolver.lifesolver.MainActivity
import app.lifesolver.lifesolver.R

private fun openAppIntent(ctx: Context, route: String): PendingIntent {
    val intent = Intent(ctx, MainActivity::class.java).apply {
        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        putExtra("widget_route", route)
    }
    return PendingIntent.getActivity(
        ctx,
        route.hashCode(),
        intent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}

private fun quickDialogIntent(ctx: Context, mode: String, reqCode: Int): PendingIntent {
    val intent = Intent(ctx, QuickWidgetActionActivity::class.java).apply {
        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        putExtra(QuickWidgetActionActivity.EXTRA_MODE, mode)
    }
    return PendingIntent.getActivity(
        ctx,
        reqCode,
        intent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}

private fun focusActionIntent(ctx: Context, action: String, reqCode: Int, presetMin: Int = 0): PendingIntent {
    val intent = Intent(ctx, FocusTimerWidgetProvider::class.java).apply {
        this.action = action
        if (presetMin > 0) putExtra("preset_min", presetMin)
    }
    return PendingIntent.getBroadcast(
        ctx,
        reqCode,
        intent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}

private fun completeTaskIntent(ctx: Context, taskId: String, reqCode: Int): PendingIntent {
    val intent = Intent(ctx, PlannerTasksWidgetProvider::class.java).apply {
        action = PlannerTasksWidgetProvider.ACTION_COMPLETE_TASK
        putExtra("task_id", taskId)
    }
    return PendingIntent.getBroadcast(
        ctx,
        reqCode,
        intent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}

// ── 1. Finance Overview Widget (Balance + Income + Expense + Budget Bar) ──
class FinanceOverviewWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        val sym = WidgetStore.getCurrency(context)
        val bal = WidgetStore.getNetBalance(context)
        val inc = WidgetStore.getTodayIncome(context)
        val exp = WidgetStore.getTodayExpense(context)
        val pct = WidgetStore.getBudgetPct(context)
        val balPrefix = if (bal < 0) "-" else ""

        for (id in ids) {
            val rv = RemoteViews(context.packageName, R.layout.widget_finance_overview)
            rv.setTextViewText(R.id.tv_balance, "$balPrefix${WidgetStore.formatMoney(sym, bal)}")
            rv.setTextViewText(R.id.tv_income_today, "+${WidgetStore.formatMoney(sym, inc)} today")
            rv.setTextViewText(R.id.tv_expense_today, "-${WidgetStore.formatMoney(sym, exp)} today")
            rv.setProgressBar(R.id.pb_budget, 100, pct, false)
            rv.setOnClickPendingIntent(R.id.widget_root, openAppIntent(context, "/finance"))
            rv.setOnClickPendingIntent(R.id.btn_add_income, quickDialogIntent(context, "income", 101))
            rv.setOnClickPendingIntent(R.id.btn_add_expense, quickDialogIntent(context, "expense", 102))
            mgr.updateAppWidget(id, rv)
        }
    }
}

// ── 2. Quick Expense Widget (-৳XYZ + huge '+' button) ────────────────────
class FinanceExpenseWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        val sym = WidgetStore.getCurrency(context)
        val exp = WidgetStore.getTodayExpense(context)
        for (id in ids) {
            val rv = RemoteViews(context.packageName, R.layout.widget_finance_expense)
            rv.setTextViewText(R.id.tv_expense_amount, "-${WidgetStore.formatMoney(sym, exp)}")
            rv.setOnClickPendingIntent(R.id.widget_root, openAppIntent(context, "/finance"))
            rv.setOnClickPendingIntent(R.id.btn_quick_expense, quickDialogIntent(context, "expense", 201))
            mgr.updateAppWidget(id, rv)
        }
    }
}

// ── 3. Quick Income Widget (+৳XYZ + huge '+' button) ─────────────────────
class FinanceIncomeWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        val sym = WidgetStore.getCurrency(context)
        val inc = WidgetStore.getTodayIncome(context)
        for (id in ids) {
            val rv = RemoteViews(context.packageName, R.layout.widget_finance_income)
            rv.setTextViewText(R.id.tv_income_amount, "+${WidgetStore.formatMoney(sym, inc)}")
            rv.setOnClickPendingIntent(R.id.widget_root, openAppIntent(context, "/finance"))
            rv.setOnClickPendingIntent(R.id.btn_quick_income, quickDialogIntent(context, "income", 202))
            mgr.updateAppWidget(id, rv)
        }
    }
}

// ── 4. Planner Today Tasks Widget (TickTick-inspired, check off directly) ─
class PlannerTasksWidgetProvider : AppWidgetProvider() {
    companion object {
        const val ACTION_COMPLETE_TASK = "app.lifesolver.widget.COMPLETE_TASK"
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_COMPLETE_TASK) {
            val taskId = intent.getStringExtra("task_id")
            if (!taskId.isNullOrBlank()) {
                WidgetStore.completeLocalTask(context, taskId)
            }
            return
        }
        super.onReceive(context, intent)
    }

    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        val tasks = WidgetStore.getTasks(context)
        val count = WidgetStore.prefs(context).getInt(WidgetStore.KEY_TODAY_COUNT, tasks.length())
        val rowIds = intArrayOf(R.id.row_task_1, R.id.row_task_2, R.id.row_task_3, R.id.row_task_4)
        val tvIds = intArrayOf(R.id.tv_task_1, R.id.tv_task_2, R.id.tv_task_3, R.id.tv_task_4)
        val dotIds = intArrayOf(R.id.dot_task_1, R.id.dot_task_2, R.id.dot_task_3, R.id.dot_task_4)

        for (id in ids) {
            val rv = RemoteViews(context.packageName, R.layout.widget_planner_tasks)
            rv.setTextViewText(R.id.tv_task_count, "$count left")
            rv.setOnClickPendingIntent(R.id.widget_root, openAppIntent(context, "/planner"))
            rv.setOnClickPendingIntent(R.id.btn_quick_task, quickDialogIntent(context, "task", 301))

            val visibleCount = minOf(tasks.length(), 4)
            rv.setViewVisibility(R.id.tv_empty_tasks, if (visibleCount == 0) View.VISIBLE else View.GONE)

            for (i in 0 until 4) {
                if (i < visibleCount) {
                    val obj = tasks.getJSONObject(i)
                    val taskId = obj.optString("id")
                    val title = obj.optString("title", "Task")
                    val prio = obj.optString("priority", "medium")
                    rv.setViewVisibility(rowIds[i], View.VISIBLE)
                    rv.setTextViewText(tvIds[i], title)
                    val dotRes = when (prio) {
                        "urgent" -> R.drawable.widget_dot_rose
                        "high" -> R.drawable.widget_dot_amber
                        else -> R.drawable.widget_dot_accent
                    }
                    rv.setInt(dotIds[i], "setBackgroundResource", dotRes)
                    rv.setOnClickPendingIntent(rowIds[i], completeTaskIntent(context, taskId, 320 + i))
                } else {
                    rv.setViewVisibility(rowIds[i], View.GONE)
                }
            }
            mgr.updateAppWidget(id, rv)
        }
    }
}

// ── 5. Focus Timer Widget (Presets + Zero-Battery Chronometer + Float Btn) ─
class FocusTimerWidgetProvider : AppWidgetProvider() {
    companion object {
        const val ACTION_TOGGLE = "app.lifesolver.widget.FOCUS_TOGGLE"
        const val ACTION_STOP = "app.lifesolver.widget.FOCUS_STOP"
        const val ACTION_PRESET = "app.lifesolver.widget.FOCUS_PRESET"
        const val ACTION_TOGGLE_OVERLAY = "app.lifesolver.widget.FOCUS_OVERLAY"
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_TOGGLE -> {
                if (WidgetStore.isFocusRunning(context)) {
                    WidgetStore.pauseFocus(context)
                } else {
                    WidgetStore.startOrResumeFocus(context)
                }
                FocusFloatingOverlayService.syncIfRunning(context)
                return
            }
            ACTION_STOP -> {
                WidgetStore.stopAndSaveFocus(context)
                FocusFloatingOverlayService.stop(context)
                return
            }
            ACTION_PRESET -> {
                val mins = intent.getIntExtra("preset_min", 25)
                WidgetStore.setFocusPreset(context, mins)
                FocusFloatingOverlayService.syncIfRunning(context)
                return
            }
            ACTION_TOGGLE_OVERLAY -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(context)) {
                    val permIntent = Intent(
                        Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                        Uri.parse("package:${context.packageName}"),
                    ).apply {
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK
                    }
                    context.startActivity(permIntent)
                } else {
                    if (!WidgetStore.isFocusRunning(context)) {
                        WidgetStore.startOrResumeFocus(context)
                    }
                    FocusFloatingOverlayService.start(context)
                }
                return
            }
        }
        super.onReceive(context, intent)
    }

    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        val running = WidgetStore.isFocusRunning(context)
        val paused = WidgetStore.isFocusPaused(context)
        val base = WidgetStore.getChronometerBase(context)
        val status = when {
            running -> "FOCUS · RUNNING"
            paused -> "FOCUS · PAUSED"
            else -> "FOCUS · ${WidgetStore.getFocusPresetMin(context)}M READY"
        }

        for (id in ids) {
            val rv = RemoteViews(context.packageName, R.layout.widget_focus_timer)
            rv.setTextViewText(R.id.tv_focus_status, status)
            rv.setChronometerCountDown(R.id.chrono_focus, true)
            rv.setChronometer(R.id.chrono_focus, base, null, running)
            rv.setTextViewText(R.id.btn_focus_start_pause, if (running) "Pause" else "Start")
            rv.setViewVisibility(R.id.btn_focus_stop, if (running || paused) View.VISIBLE else View.GONE)

            rv.setOnClickPendingIntent(R.id.widget_root, openAppIntent(context, "/focus"))
            rv.setOnClickPendingIntent(R.id.btn_focus_start_pause, focusActionIntent(context, ACTION_TOGGLE, 401))
            rv.setOnClickPendingIntent(R.id.btn_focus_stop, focusActionIntent(context, ACTION_STOP, 402))
            rv.setOnClickPendingIntent(R.id.btn_preset_15, focusActionIntent(context, ACTION_PRESET, 411, 15))
            rv.setOnClickPendingIntent(R.id.btn_preset_25, focusActionIntent(context, ACTION_PRESET, 412, 25))
            rv.setOnClickPendingIntent(R.id.btn_preset_45, focusActionIntent(context, ACTION_PRESET, 413, 45))
            rv.setOnClickPendingIntent(R.id.btn_toggle_overlay, focusActionIntent(context, ACTION_TOGGLE_OVERLAY, 420))
            mgr.updateAppWidget(id, rv)
        }
    }
}

// ── 6. Minimal Focus Pill Widget (Ultra-compact 2×1 / resizable) ──────────
class FocusMinimalWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        val running = WidgetStore.isFocusRunning(context)
        val base = WidgetStore.getChronometerBase(context)

        for (id in ids) {
            val rv = RemoteViews(context.packageName, R.layout.widget_focus_minimal)
            rv.setChronometerCountDown(R.id.chrono_focus_min, true)
            rv.setChronometer(R.id.chrono_focus_min, base, null, running)
            rv.setTextViewText(R.id.btn_focus_min_toggle, if (running) "❚❚" else "▶")
            rv.setOnClickPendingIntent(R.id.widget_root, openAppIntent(context, "/focus"))
            rv.setOnClickPendingIntent(R.id.btn_focus_min_toggle, focusActionIntent(context, FocusTimerWidgetProvider.ACTION_TOGGLE, 501))
            mgr.updateAppWidget(id, rv)
        }
    }
}
