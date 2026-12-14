package app.shuin.android.ui.capture

import android.content.Intent
import android.os.Bundle
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.runtime.getValue
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import app.shuin.android.ShuinApplication
import app.shuin.android.data.settings.ThemeMode
import app.shuin.android.ui.theme.ShuinTheme

/** Quick capture from the widget, tile, launcher shortcut or Share: one field, saved where Settings say. */
class CaptureActivity : ComponentActivity() {
    private val container by lazy { (application as ShuinApplication).container }

    private val viewModel: CaptureViewModel by viewModels {
        viewModelFactory {
            initializer {
                val shared = if (intent?.action == Intent.ACTION_SEND) {
                    CaptureViewModel.sharedText(
                        intent.getStringExtra(Intent.EXTRA_SUBJECT), intent.getStringExtra(Intent.EXTRA_TEXT),
                    )
                } else ""
                CaptureViewModel(container.notes, container.settings, shared)
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            val settings by container.settings.settings.collectAsStateWithLifecycle()
            val state by viewModel.state.collectAsStateWithLifecycle()
            val dark = when (settings.theme) {
                ThemeMode.SYSTEM -> isSystemInDarkTheme()
                ThemeMode.LIGHT -> false
                ThemeMode.DARK -> true
            }
            ShuinTheme(dark) {
                CaptureScreen(state, viewModel::setText, onSave = ::save, onCancel = ::finish)
            }
        }
    }

    private fun save() = viewModel.save { destination ->
        if (destination != null) {
            val (message, tag) = savedMessage(destination)
            Toast.makeText(applicationContext, getString(message, tag), Toast.LENGTH_SHORT).show()
        }
        finish()
    }

    companion object {
        const val ACTION_CAPTURE = "app.shuin.android.action.CAPTURE"
    }
}
