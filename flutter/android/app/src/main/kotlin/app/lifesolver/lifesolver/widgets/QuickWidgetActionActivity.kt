package app.lifesolver.lifesolver.widgets

import android.app.Activity
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.text.InputType
import android.view.Gravity
import android.view.ViewGroup
import android.view.Window
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast

/**
 * Lightweight, zero-Flutter-cold-start translucent popup dialog triggered directly
 * from Home Screen widget '+' buttons so users can add Expenses, Income, or Tasks
 * cleanly OUTSIDE the app.
 */
class QuickWidgetActionActivity : Activity() {
    companion object {
        const val EXTRA_MODE = "mode" // "expense" | "income" | "task"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(Window.FEATURE_NO_TITLE)
        window.setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))

        val mode = intent.getStringExtra(EXTRA_MODE) ?: "expense"
        val isTask = mode == "task"
        val isIncome = mode == "income"
        val accentHex = when {
            isTask -> "#6366F1"
            isIncome -> "#10B981"
            else -> "#F43F5E"
        }
        val titleText = when {
            isTask -> "Quick Add Task"
            isIncome -> "Quick Add Income (${WidgetStore.getCurrency(this)})"
            else -> "Quick Add Expense (${WidgetStore.getCurrency(this)})"
        }

        val dp = { v: Int -> (v * resources.displayMetrics.density).toInt() }

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(20), dp(18), dp(20), dp(16))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#F5141720"))
                cornerRadius = dp(24).toFloat()
                setStroke(dp(1), Color.parseColor("#33FFFFFF"))
            }
        }

        val title = TextView(this).apply {
            text = titleText
            setTextColor(Color.parseColor("#F5F7FA"))
            textSize = 16f
            paint.isFakeBoldText = true
        }
        card.addView(title)

        val inputBg = {
            GradientDrawable().apply {
                setColor(Color.parseColor("#1FFFFFFF"))
                cornerRadius = dp(12).toFloat()
            }
        }

        val primaryInput = EditText(this).apply {
            hint = if (isTask) "What needs to be done?" else "Amount (e.g. 250)"
            setHintTextColor(Color.parseColor("#8894A3B8"))
            setTextColor(Color.WHITE)
            background = inputBg()
            setPadding(dp(14), dp(12), dp(14), dp(12))
            inputType = if (isTask) InputType.TYPE_CLASS_TEXT else (InputType.TYPE_CLASS_NUMBER or InputType.TYPE_NUMBER_FLAG_DECIMAL)
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(12) }
        }
        card.addView(primaryInput)

        val noteInput = if (!isTask) {
            EditText(this).apply {
                hint = if (isIncome) "Source (optional)" else "What for? (optional)"
                setHintTextColor(Color.parseColor("#8894A3B8"))
                setTextColor(Color.WHITE)
                background = inputBg()
                setPadding(dp(14), dp(12), dp(14), dp(12))
                layoutParams = LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.WRAP_CONTENT,
                ).apply { topMargin = dp(10) }
            }.also { card.addView(it) }
        } else {
            null
        }

        val btnRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.END
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(16) }
        }

        val cancelBtn = Button(this).apply {
            text = "Cancel"
            setTextColor(Color.parseColor("#94A3B8"))
            background = null
            setOnClickListener { finish() }
        }
        btnRow.addView(cancelBtn)

        val saveBtn = Button(this).apply {
            text = "Save"
            setTextColor(Color.WHITE)
            background = GradientDrawable().apply {
                setColor(Color.parseColor(accentHex))
                cornerRadius = dp(999).toFloat()
            }
            setPadding(dp(20), 0, dp(20), 0)
            setOnClickListener {
                val raw = primaryInput.text.toString().trim()
                if (isTask) {
                    if (raw.isEmpty()) return@setOnClickListener
                    WidgetStore.addLocalTask(this@QuickWidgetActionActivity, raw, "medium")
                    Toast.makeText(this@QuickWidgetActionActivity, "Task added!", Toast.LENGTH_SHORT).show()
                } else {
                    val amt = raw.toDoubleOrNull()
                    if (amt == null || amt <= 0) {
                        Toast.makeText(this@QuickWidgetActionActivity, "Enter a valid amount", Toast.LENGTH_SHORT).show()
                        return@setOnClickListener
                    }
                    val note = noteInput?.text?.toString()?.trim().orEmpty()
                    WidgetStore.addLocalTransaction(this@QuickWidgetActionActivity, mode, amt, note)
                    Toast.makeText(this@QuickWidgetActionActivity, "Saved!", Toast.LENGTH_SHORT).show()
                }
                finish()
            }
        }
        btnRow.addView(saveBtn)
        card.addView(btnRow)

        val root = LinearLayout(this).apply {
            gravity = Gravity.CENTER
            setPadding(dp(24), dp(24), dp(24), dp(24))
            addView(
                card,
                LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.WRAP_CONTENT,
                ),
            )
        }
        setContentView(root)
        window.setLayout(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT)
        primaryInput.requestFocus()
    }
}
