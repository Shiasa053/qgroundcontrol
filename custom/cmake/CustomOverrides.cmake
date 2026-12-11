# ============================================================================
# QGroundControl Pilot - build overrides
# Basic (pilot) / Advanced (technician) edition of QGroundControl v5.1.5
# ============================================================================

# Own name, so it installs next to the normal QGroundControl instead of replacing it,
# and keeps its own settings.
set(QGC_APP_NAME "QGroundControl-Pilot" CACHE STRING "App Name" FORCE)
set(QGC_ANDROID_PACKAGE_NAME "org.mavlink.qgroundcontrolpilot" CACHE STRING "Android package identifier" FORCE)

# Both ArduPilot and PX4 stay supported (the F960 runs ArduCopter).
