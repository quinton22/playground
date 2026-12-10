package dev.playground.true_size_print

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.print.PrintAttributes
import android.print.PrintAttributes.Margins
import android.print.PrintAttributes.MediaSize
import android.print.PrintAttributes.Resolution
import android.print.PrinterCapabilitiesInfo
import android.print.PrinterId
import android.print.PrinterInfo
import android.printservice.PrintJob
import android.printservice.PrintService
import android.printservice.PrinterDiscoverySession
import java.io.File
import java.io.FileInputStream
import java.util.Locale
import kotlin.concurrent.thread

/**
 * A virtual printer named "True Size Print".
 *
 * Printing to it from any app (Settings › Connected devices › Printing turns
 * it on) doesn't print anything: the PDF the app produced is saved and opened
 * in True Size Print, where it can be resized and printed on a real printer.
 */
class TrueSizePrintService : PrintService() {
    companion object {
        const val NOTIFICATION_ID = 1
        private const val NOTIFICATION_CHANNEL = "printed_documents"
        private const val LOCAL_PRINTER_ID = "true-size-print"
    }

    private val main = Handler(Looper.getMainLooper())

    override fun onCreatePrinterDiscoverySession(): PrinterDiscoverySession =
        object : PrinterDiscoverySession() {
            override fun onStartPrinterDiscovery(priorityList: List<PrinterId>) {
                addPrinters(listOf(printerInfo(withCapabilities = false)))
            }

            override fun onStartPrinterStateTracking(printerId: PrinterId) {
                // The print dialog asks for capabilities once the printer is chosen.
                addPrinters(listOf(printerInfo(withCapabilities = true)))
            }

            override fun onStopPrinterDiscovery() {}
            override fun onValidatePrinters(printerIds: List<PrinterId>) {}
            override fun onStopPrinterStateTracking(printerId: PrinterId) {}
            override fun onDestroy() {}
        }

    private fun printerInfo(withCapabilities: Boolean): PrinterInfo {
        val id = generatePrinterId(LOCAL_PRINTER_ID)
        val builder = PrinterInfo.Builder(id, getString(R.string.printer_name), PrinterInfo.STATUS_IDLE)
            .setDescription(getString(R.string.printer_description))
        if (withCapabilities) builder.setCapabilities(capabilities(id))
        return builder.build()
    }

    private fun capabilities(id: PrinterId): PrinterCapabilitiesInfo {
        val country = Locale.getDefault().country
        val letterDefault = country in setOf("US", "CA", "MX", "PH", "CL", "CO", "VE")
        val sizes = listOf(
            MediaSize.NA_LETTER to letterDefault,
            MediaSize.ISO_A4 to !letterDefault,
            MediaSize.NA_LEGAL to false,
            MediaSize.NA_TABLOID to false,
            MediaSize.ISO_A3 to false,
            MediaSize.ISO_A5 to false,
            MediaSize.NA_INDEX_4X6 to false,
            MediaSize.NA_INDEX_5X8 to false,
        )
        return PrinterCapabilitiesInfo.Builder(id).apply {
            sizes.forEach { (size, isDefault) -> addMediaSize(size, isDefault) }
            addResolution(Resolution("300dpi", "300 dpi", 300, 300), true)
            setColorModes(
                PrintAttributes.COLOR_MODE_COLOR or PrintAttributes.COLOR_MODE_MONOCHROME,
                PrintAttributes.COLOR_MODE_COLOR,
            )
            // No margins, so the document keeps its full page.
            setMinMargins(Margins.NO_MARGINS)
        }.build()
    }

    override fun onPrintJobQueued(printJob: PrintJob) {
        if (!printJob.isQueued) return
        printJob.start()
        val label = printJob.info.label.ifBlank { "Printed document" }
        val name = if (label.endsWith(".pdf", ignoreCase = true)) label else "$label.pdf"
        val data = printJob.document.data
        if (data == null) {
            printJob.fail(getString(R.string.printer_no_document))
            return
        }
        thread(name = "save-print-job") {
            try {
                val dir = File(cacheDir, "incoming").apply { mkdirs() }
                val target = File.createTempFile("printed", ".pdf", dir)
                data.use { pfd ->
                    FileInputStream(pfd.fileDescriptor).use { input ->
                        target.outputStream().use { input.copyTo(it) }
                    }
                }
                main.post {
                    printJob.complete()
                    openInApp(name, target)
                }
            } catch (e: Exception) {
                main.post { printJob.fail(e.message ?: getString(R.string.printer_no_document)) }
            }
        }
    }

    override fun onRequestCancelPrintJob(printJob: PrintJob) {
        printJob.cancel()
    }

    /**
     * Opens the document in the app. Android may block a service from
     * starting an activity, so a notification that opens it is posted first;
     * [MainActivity] removes it once the document arrives.
     */
    private fun openInApp(name: String, file: File) {
        val intent = Intent(this, MainActivity::class.java)
            .setAction(MainActivity.ACTION_OPEN_PRINTED)
            .putExtra(MainActivity.EXTRA_PATH, file.path)
            .putExtra(MainActivity.EXTRA_NAME, name)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        postNotification(name, intent)
        try {
            startActivity(intent)
        } catch (_: Exception) {
            // The notification is still there.
        }
    }

    private fun postNotification(name: String, intent: Intent) {
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (!manager.areNotificationsEnabled()) return
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(
                    NOTIFICATION_CHANNEL,
                    getString(R.string.notification_channel_name),
                    NotificationManager.IMPORTANCE_HIGH,
                )
            )
            Notification.Builder(this, NOTIFICATION_CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this).setPriority(Notification.PRIORITY_HIGH)
        }
        val pending = PendingIntent.getActivity(
            this, 0, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = builder
            .setSmallIcon(R.drawable.ic_stat_print)
            .setContentTitle(getString(R.string.notification_title))
            .setContentText(name)
            .setContentIntent(pending)
            .setAutoCancel(true)
            .build()
        try {
            manager.notify(NOTIFICATION_ID, notification)
        } catch (_: SecurityException) {
            // Notification permission was refused.
        }
    }
}
