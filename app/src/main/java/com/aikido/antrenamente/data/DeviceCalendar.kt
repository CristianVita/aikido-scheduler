package com.aikido.antrenamente.data

import android.Manifest
import android.content.ContentUris
import android.content.Context
import android.content.pm.PackageManager
import android.provider.CalendarContract.Attendees
import android.provider.CalendarContract.Events
import android.provider.CalendarContract.Instances
import com.aikido.antrenamente.domain.CalendarEvent
import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId

/** Reads the calendars synced on the phone (Google Calendar included); nothing leaves the device. */
object DeviceCalendar {
    fun hasPermission(context: Context): Boolean =
        context.checkSelfPermission(Manifest.permission.READ_CALENDAR) == PackageManager.PERMISSION_GRANTED

    /** Timed events on [day]; all-day, cancelled and declined events are left out. */
    fun events(context: Context, day: LocalDate): List<CalendarEvent> {
        if (!hasPermission(context)) return emptyList()
        val zone = ZoneId.systemDefault()
        val uri = Instances.CONTENT_URI.buildUpon().also {
            ContentUris.appendId(it, day.atStartOfDay(zone).toInstant().toEpochMilli())
            ContentUris.appendId(it, day.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli())
        }.build()
        val selection = "${Instances.ALL_DAY} = 0" +
            " AND (${Instances.STATUS} IS NULL OR ${Instances.STATUS} != ${Events.STATUS_CANCELED})" +
            " AND (${Instances.SELF_ATTENDEE_STATUS} IS NULL" +
            " OR ${Instances.SELF_ATTENDEE_STATUS} != ${Attendees.ATTENDEE_STATUS_DECLINED})"
        val projection = arrayOf(Instances.TITLE, Instances.BEGIN, Instances.END)
        val time = { millis: Long -> LocalDateTime.ofInstant(Instant.ofEpochMilli(millis), zone) }
        return runCatching {
            context.contentResolver.query(uri, projection, selection, null, null)?.use { cursor ->
                buildList {
                    while (cursor.moveToNext()) {
                        add(
                            CalendarEvent(
                                title = cursor.getString(0)?.takeIf { it.isNotBlank() } ?: "un eveniment",
                                start = time(cursor.getLong(1)),
                                end = time(cursor.getLong(2)),
                            ),
                        )
                    }
                }
            }
        }.getOrNull().orEmpty()
    }
}
