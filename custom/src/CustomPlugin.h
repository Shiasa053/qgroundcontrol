#pragma once

// QGroundControl Pilot
//
// Two modes in one program:
//   Basic    - default. Simplified screens for pilots: fly, plan, camera. No vehicle setup,
//              no parameters, no analyze tools, only safe flight modes, checklist enforced.
//   Advanced - the regular QGroundControl for technicians. Protected by a PIN.
//
// The mode is chosen at startup (saved in the settings file). Switching mode restarts the program.

#include <QtCore/QLoggingCategory>
#include <QtQml/QQmlAbstractUrlInterceptor>

#include "QGCCorePlugin.h"
#include "QGCOptions.h"

class QQmlApplicationEngine;
class PlanCreator;
class PlanMasterController;
class Vehicle;

Q_DECLARE_LOGGING_CATEGORY(CustomLog)

/*===========================================================================*/

class CustomFlyViewOptions : public QGCFlyViewOptions
{
    Q_OBJECT

public:
    CustomFlyViewOptions(bool basicMode, QGCOptions *options, QObject *parent = nullptr);

    bool showMultiVehicleList() const final { return !_basicMode; }
    // Emergency stop cuts the motors in the air - technicians only
    bool guidedBarShowEmergencyStop() const final { return !_basicMode; }
    bool guidedBarShowOrbit() const final { return !_basicMode; }
    bool guidedBarShowROI() const final { return !_basicMode; }

private:
    bool _basicMode = true;
};

/*===========================================================================*/

class CustomOptions : public QGCOptions
{
    Q_OBJECT

public:
    CustomOptions(bool basicMode, QObject *parent = nullptr);

    bool showFirmwareUpgrade() const final { return !_basicMode; }
    bool multiVehicleEnabled() const final { return !_basicMode; }
    bool showMissionAbsoluteAltitude() const final { return !_basicMode; }
    bool showSimpleMissionStart() const final { return _basicMode; }
    bool showPX4LogTransferOptions() const final { return !_basicMode; }
    const QGCFlyViewOptions *flyViewOptions() const final { return _flyViewOptions; }

private:
    bool _basicMode = true;
    CustomFlyViewOptions *_flyViewOptions = nullptr;
};

/*===========================================================================*/

class CustomPlugin : public QGCCorePlugin
{
    Q_OBJECT
    Q_PROPERTY(bool basicMode   READ basicMode  CONSTANT)
    Q_PROPERTY(bool pinIsSet    READ pinIsSet   NOTIFY pinIsSetChanged)
    // Pilot-mode plan limits, set by a technician. 0 = no limit / not set.
    Q_PROPERTY(int batteryFlightMinutes READ batteryFlightMinutes WRITE setBatteryFlightMinutes NOTIFY pilotLimitsChanged)
    Q_PROPERTY(int maxMissionAltitude   READ maxMissionAltitude   WRITE setMaxMissionAltitude   NOTIFY pilotLimitsChanged)
    Q_PROPERTY(int maxMissionDistance   READ maxMissionDistance   WRITE setMaxMissionDistance   NOTIFY pilotLimitsChanged)

public:
    explicit CustomPlugin(QObject *parent = nullptr);

    static QGCCorePlugin *instance();

    // Overrides from QGCCorePlugin
    QGCOptions *options() final { return _options; }
    void cleanup() final;
    void adjustSettingMetaData(const QString &settingsGroup, FactMetaData &metaData, bool &userVisible) final;
    QString showAdvancedUIMessage() const final;
    QQmlApplicationEngine *createQmlApplicationEngine(QObject *parent) final;
    void destroyQmlApplicationEngine(QQmlApplicationEngine *qmlEngine) final;
    QVariantList complexMissionItemNames(Vehicle *vehicle) final;
    QList<PlanCreator *> planCreators(PlanMasterController *planMasterController) final;

    bool basicMode() const { return _basicMode; }
    bool pinIsSet() const;

    int batteryFlightMinutes() const;
    int maxMissionAltitude() const;
    int maxMissionDistance() const;
    void setBatteryFlightMinutes(int minutes);
    void setMaxMissionAltitude(int meters);
    void setMaxMissionDistance(int meters);

    /// Sets the technician PIN (4-8 digits). Returns false if the PIN is not valid.
    Q_INVOKABLE bool setPin(const QString &pin);
    /// Returns true if the PIN matches the saved technician PIN.
    Q_INVOKABLE bool checkPin(const QString &pin) const;
    /// Saves the new mode. The program restarts in that mode when it closes.
    Q_INVOKABLE void requestModeChange(bool advanced);

signals:
    void pinIsSetChanged();
    void pilotLimitsChanged();

private:
    static QString _hashPin(const QString &pin, const QByteArray &salt);
    static bool _pinFormatValid(const QString &pin);
    static int _readLimit(const char *key, int defaultValue);
    void _writeLimit(const char *key, int value);

    bool _basicMode = true;
    bool _restartPending = false;
    CustomOptions *_options = nullptr;
    QQmlApplicationEngine *_qmlEngine = nullptr;
    class CustomOverrideInterceptor *_urlInterceptor = nullptr;
};

/*===========================================================================*/

/// Swaps stock QML files for the ones in custom.qrc:
///   qrc:/CustomBasic/<path>  - used in Basic mode only
///   qrc:/Custom/<path>       - used in both modes
class CustomOverrideInterceptor : public QQmlAbstractUrlInterceptor
{
public:
    explicit CustomOverrideInterceptor(bool basicMode);

    QUrl intercept(const QUrl &url, QQmlAbstractUrlInterceptor::DataType type) final;

private:
    bool _basicMode = true;
};
