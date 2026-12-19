package dev.codespacepilot.app

import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "dev.codespacepilot.app/termux"
        private const val TERMUX_PACKAGE = "com.termux"
        private const val TERMUX_SERVICE = "com.termux.app.RunCommandService"
        private const val ACTION_RUN_COMMAND = "com.termux.RUN_COMMAND"

        private const val EXTRA_COMMAND_PATH = "com.termux.RUN_COMMAND_PATH"
        private const val EXTRA_ARGUMENTS = "com.termux.RUN_COMMAND_ARGUMENTS"
        private const val EXTRA_WORKDIR = "com.termux.RUN_COMMAND_WORKDIR"
        private const val EXTRA_BACKGROUND = "com.termux.RUN_COMMAND_BACKGROUND"
        private const val EXTRA_SESSION_ACTION = "com.termux.RUN_COMMAND_SESSION_ACTION"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isTermuxInstalled" -> result.success(isTermuxInstalled())
                    "openTermux" -> result.success(openTermux())
                    "runCommand" -> {
                        val path = call.argument<String>("path")
                            ?: "/data/data/com.termux/files/usr/bin/bash"
                        val args = call.argument<List<String>>("args") ?: emptyList()
                        val workdir = call.argument<String>("workdir")
                            ?: "/data/data/com.termux/files/home"
                        val background = call.argument<Boolean>("background") ?: true

                        try {
                            runTermuxCommand(path, args.toTypedArray(), workdir, background)
                            result.success(true)
                        } catch (e: SecurityException) {
                            result.error(
                                "PERMISSION_DENIED",
                                "Allow external apps in ~/.termux/termux.properties and grant RUN_COMMAND permission.",
                                e.message
                            )
                        } catch (e: Exception) {
                            result.error("TERMUX_ERROR", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun isTermuxInstalled(): Boolean {
        return try {
            packageManager.getPackageInfo(TERMUX_PACKAGE, 0)
            true
        } catch (_: PackageManager.NameNotFoundException) {
            false
        }
    }

    private fun openTermux(): Boolean {
        val launchIntent = packageManager.getLaunchIntentForPackage(TERMUX_PACKAGE) ?: return false
        return try {
            startActivity(launchIntent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    private fun runTermuxCommand(
        path: String,
        args: Array<String>,
        workdir: String,
        background: Boolean
    ) {
        val intent = Intent(ACTION_RUN_COMMAND).apply {
            setClassName(TERMUX_PACKAGE, TERMUX_SERVICE)
            putExtra(EXTRA_COMMAND_PATH, path)
            putExtra(EXTRA_ARGUMENTS, args)
            putExtra(EXTRA_WORKDIR, workdir)
            putExtra(EXTRA_BACKGROUND, background)
            putExtra(EXTRA_SESSION_ACTION, "0")
        }
        startService(intent)
    }
}
