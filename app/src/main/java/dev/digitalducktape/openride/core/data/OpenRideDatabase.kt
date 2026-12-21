package dev.digitalducktape.openride.core.data

import androidx.room.Database
import androidx.room.RoomDatabase
import androidx.sqlite.db.SupportSQLiteDatabase
import dev.digitalducktape.openride.core.content.ContentSource
import dev.digitalducktape.openride.core.content.ContentSourceDao
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

@Database(
    entities = [Profile::class, Ride::class, RideSample::class, ContentSource::class, GameResult::class, NeonAttempt::class],
    version = 12,
    exportSchema = true,
)
abstract class OpenRideDatabase : RoomDatabase() {
    abstract fun profileDao(): ProfileDao
    abstract fun rideDao(): RideDao
    abstract fun contentSourceDao(): ContentSourceDao
    abstract fun gameResultDao(): GameResultDao
    abstract fun neonAttemptDao(): NeonAttemptDao

    companion object {
        const val DATABASE_NAME = "openride.db"
    }
}

/**
 * Adds BLE heart-rate support (PRD P1-4, T17): a per-rider paired-strap address on
 * [Profile], and a per-second optional heart rate reading on [RideSample]. Both are nullable
 * columns with no default-value backfill needed — every existing row simply reads back
 * `null` (no strap paired / no HR recorded), which is exactly the "not paired yet" state for
 * data that predates this feature.
 */
val MIGRATION_1_2 = object : androidx.room.migration.Migration(1, 2) {
    override fun migrate(db: SupportSQLiteDatabase) {
        db.execSQL("ALTER TABLE profiles ADD COLUMN pairedHrDeviceAddress TEXT")
        db.execSQL("ALTER TABLE ride_samples ADD COLUMN heartRateBpm INTEGER")
    }
}

/**
 * Records which class a ride played ([Ride.videoId], v2 in-app player) so the Classes tab
 * can badge already-taken videos. Nullable with no backfill: every pre-existing ride —
 * including v1 rides that launched the YouTube app, where the app never knew when playback
 * ended — reads back `null`, i.e. "no class attached".
 */
val MIGRATION_2_3 = object : androidx.room.migration.Migration(2, 3) {
    override fun migrate(db: SupportSQLiteDatabase) {
        db.execSQL("ALTER TABLE rides ADD COLUMN videoId TEXT")
    }
}

/**
 * Adds camera profile photos ([Profile.avatarPhotoPath]): the absolute path of the rider's
 * cropped avatar photo on disk. Nullable with no backfill — every existing profile reads back
 * `null`, i.e. "still using the emoji avatar".
 */
val MIGRATION_3_4 = object : androidx.room.migration.Migration(3, 4) {
    override fun migrate(db: SupportSQLiteDatabase) {
        db.execSQL("ALTER TABLE profiles ADD COLUMN avatarPhotoPath TEXT")
    }
}

/**
 * Adds the rider-manageable Classes catalog (`content_sources`): the channel list moves out
 * of the hard-coded `ChannelConfig` object so channels and playlists can be added and hidden
 * at runtime. The table is created empty and seeded on first access by
 * [dev.digitalducktape.openride.core.content.ContentSourceRepository.seedIfEmpty], so an
 * upgrading install gets the same catalog a fresh one does — including channels added to the
 * seed list in later app versions, for anyone whose table is still empty.
 */
val MIGRATION_4_5 = object : androidx.room.migration.Migration(4, 5) {
    override fun migrate(db: SupportSQLiteDatabase) {
        db.execSQL(
            "CREATE TABLE IF NOT EXISTS `content_sources` (" +
                "`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, " +
                "`sourceType` TEXT NOT NULL, `youtubeId` TEXT NOT NULL, " +
                "`displayName` TEXT NOT NULL, `category` TEXT NOT NULL, " +
                "`builtIn` INTEGER NOT NULL, `hidden` INTEGER NOT NULL, " +
                "`position` INTEGER NOT NULL)",
        )
        db.execSQL(
            "CREATE UNIQUE INDEX IF NOT EXISTS `index_content_sources_youtubeId` " +
                "ON `content_sources` (`youtubeId`)",
        )
    }
}

/**
 * Mini-games recording (#35, with #33's head tracker): a session records as one ride plus one
 * `game_results` row per segment.
 * - [Ride.gamePlan]: which session plan a ride recorded; `null` for every existing ride.
 * - [Profile.headCalibration]: the rider's camera lean extremes as JSON; `null` until the
 *   first calibration, which is exactly "not calibrated yet".
 * - `game_results`, created empty, cascading with its ride.
 */
val MIGRATION_5_6 = object : androidx.room.migration.Migration(5, 6) {
    override fun migrate(db: SupportSQLiteDatabase) {
        db.execSQL("ALTER TABLE rides ADD COLUMN gamePlan TEXT")
        db.execSQL("ALTER TABLE profiles ADD COLUMN headCalibration TEXT")
        db.execSQL(
            "CREATE TABLE IF NOT EXISTS `game_results` (" +
                "`rideId` INTEGER NOT NULL, `segmentIndex` INTEGER NOT NULL, " +
                "`gameId` TEXT NOT NULL, `role` TEXT NOT NULL, `difficulty` TEXT NOT NULL, " +
                "`startSec` INTEGER NOT NULL, `durationSec` INTEGER NOT NULL, " +
                "`score` REAL NOT NULL, `stars` INTEGER NOT NULL, `won` INTEGER, " +
                "`skipped` INTEGER NOT NULL, `statsJson` TEXT NOT NULL, " +
                "PRIMARY KEY(`rideId`, `segmentIndex`), FOREIGN KEY(`rideId`) REFERENCES " +
                "`rides`(`id`) ON UPDATE NO ACTION ON DELETE CASCADE )",
        )
        db.execSQL("CREATE INDEX IF NOT EXISTS `index_game_results_gameId` ON `game_results` (`gameId`)")
    }
}

/**
 * Game variants (#39): `game_results.variant` holds a game's own variant, such as Dodge Ball's
 * `catch` mode, so bests and leaderboards are kept per variant. Existing rows are `""`.
 */
val MIGRATION_6_7 = object : androidx.room.migration.Migration(6, 7) {
    override fun migrate(db: SupportSQLiteDatabase) {
        db.execSQL("ALTER TABLE game_results ADD COLUMN variant TEXT NOT NULL DEFAULT ''")
    }
}

/**
 * The Games hub (spec 2026-10-19, §5.3): one ride is now a whole visit, which can hold several
 * plans, so each result row names its plan. Additive only:
 * - `game_results.planId`: null in existing rows, which read their plan through
 *   `rides.gamePlan` (the DAO queries use `COALESCE(planId, gamePlan)`);
 * - `game_results.planRun`: the plan's 0-based run within the ride, 0 in existing rows (each
 *   of which is the only run in its ride), so their bests are unchanged.
 */
val MIGRATION_7_8 = object : androidx.room.migration.Migration(7, 8) {
    override fun migrate(db: SupportSQLiteDatabase) {
        db.execSQL("ALTER TABLE game_results ADD COLUMN planId TEXT")
        db.execSQL("ALTER TABLE game_results ADD COLUMN planRun INTEGER NOT NULL DEFAULT 0")
    }
}

/** NEON VECTOR durable attempts and explicit record eligibility, additive to all existing rides. */
val MIGRATION_8_9 = object : androidx.room.migration.Migration(8, 9) {
    override fun migrate(db: SupportSQLiteDatabase) {
        db.execSQL("ALTER TABLE game_results ADD COLUMN recordEligible INTEGER NOT NULL DEFAULT 1")
        db.execSQL("CREATE TABLE IF NOT EXISTS `neon_attempts` (`attemptId` TEXT NOT NULL, `profileId` INTEGER, " +
            "`comparisonKey` TEXT NOT NULL, `courseId` TEXT NOT NULL, `status` TEXT NOT NULL, " +
            "`scoreUnits` INTEGER NOT NULL, `elapsedMs` INTEGER NOT NULL, `updatedMs` INTEGER NOT NULL, " +
            "`payloadJson` TEXT NOT NULL, PRIMARY KEY(`attemptId`), FOREIGN KEY(`profileId`) REFERENCES `profiles`(`id`) ON UPDATE NO ACTION ON DELETE CASCADE)")
        db.execSQL("CREATE INDEX IF NOT EXISTS `index_neon_attempts_profileId` ON `neon_attempts` (`profileId`)")
        db.execSQL("CREATE INDEX IF NOT EXISTS `index_neon_attempts_profileId_comparisonKey` ON `neon_attempts` (`profileId`, `comparisonKey`)")
    }
}

/**
 * Owner-requested, one-time Lane Smash score reset for build 36. Room runs this inside
 * its upgrade transaction and records version 10 only on success. Future opens and
 * in-place updates therefore retain new attempts. Profiles, ride telemetry, preferences
 * and other games' results remain intact. Keeping profiles also prevents the automatic
 * empty-database restore from bringing the discarded scores back on this upgrade.
 */
val MIGRATION_9_10 = object : androidx.room.migration.Migration(9, 10) {
    override fun migrate(db: SupportSQLiteDatabase) {
        db.execSQL("DELETE FROM neon_attempts")
        db.execSQL("DELETE FROM game_results WHERE gameId = 'neon_vector'")
    }
}

/**
 * A second explicit score reset requested for the doubled-burst catalog in build 37.
 * Separate from 9→10 so riders who already installed build 36 reset exactly once again.
 * Room commits this with version 11; subsequent opens/updates preserve new records.
 */
val MIGRATION_10_11 = object : androidx.room.migration.Migration(10, 11) {
    override fun migrate(db: SupportSQLiteDatabase) {
        db.execSQL("DELETE FROM neon_attempts")
        db.execSQL("DELETE FROM game_results WHERE gameId = 'neon_vector'")
    }
}

/** Kid v3 changes travel speed. Reset only its predecessors' scores and ghosts once.
 * The outer game difficulty is "standard" even on Kid rides. Inspect the nested result,
 * and use the plan for skipped segments with no result. No changes to rides or samples.
 */
val MIGRATION_11_12 = object : androidx.room.migration.Migration(11, 12) {
    override fun migrate(db: SupportSQLiteDatabase) {
        // Android 11 does not guarantee SQLite JSON functions. Filter candidates before
        // parsing so the common adult case never loads the full ghost into memory.
        fun tier(payload: String, field: String) = runCatching {
            Json.parseToJsonElement(payload).jsonObject[field]?.jsonObject
                ?.get("difficulty")?.jsonPrimitive?.content
        }.getOrNull()

        val attempts = mutableListOf<String>()
        db.query("""SELECT attemptId, payloadJson FROM neon_attempts WHERE instr(payloadJson, '"kid"') > 0""").use { rows ->
            while (rows.moveToNext()) {
                if (tier(rows.getString(1), "result") == "kid") attempts.add(rows.getString(0))
            }
        }
        attempts.forEach { db.execSQL("DELETE FROM neon_attempts WHERE attemptId = ?", arrayOf(it)) }

        val results = mutableListOf<Long>()
        db.query(
            """SELECT rowid, statsJson, planId FROM game_results WHERE gameId = 'neon_vector'
               AND (instr(statsJson, '"kid"') > 0 OR planId GLOB 'neon:*:kid:*')"""
        ).use { rows ->
            while (rows.moveToNext()) {
                val difficulty = tier(rows.getString(1), "neon") ?: rows.getString(2)?.split(':')?.getOrNull(3)
                if (difficulty == "kid") results.add(rows.getLong(0))
            }
        }
        results.forEach { db.execSQL("DELETE FROM game_results WHERE rowid = ?", arrayOf(it)) }
    }
}
