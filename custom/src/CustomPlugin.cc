#include "CustomPlugin.h"

#include "AppSettings.h"
#include "BlankPlanCreator.h"
#include "FactMetaData.h"
#include "FlightModeSettings.h"
#include "FlyViewSettings.h"
#include "PlanCreator.h"
#include "PlanViewSettings.h"
#include "QGCLoggingCategory.h"
#include "QGCMAVLink.h"
#include "SurveyComplexItem.h"
#include "SurveyPlanCreator.h"

#include <QtCore/QApplicationStatic>
#include <QtCore/QCoreApplication>
#include <QtCore/QCryptographicHash>
#include <QtCore/QFile>
#include <QtCore/QProcess>
#include <QtCore/QRandomGenerator>
#include <QtCore/QRegularExpression>
#include <QtCore/QSettings>
#include <QtQml/QQmlApplicationEngine>

QGC_LOGGING_CATEGORY(CustomLog, "Custom.CustomPlugin")

Q_APPLICATION_STATIC(CustomPlugin, _customPluginInstance);

namespace {
    constexpr const char *kSettingsGroup    = "PilotMode";
    constexpr const char *kAdvancedKey      = "advanced";
    constexpr const char *kPinHashKey       = "pinHash";
    constexpr const char *kPinSaltKey       = "pinSalt";
    constexpr const char *kBatteryMinKey    = "batteryFlightMinutes";
    constexpr const char *kMaxAltKey        = "maxMissionAltitude";
    constexpr const char *kMaxDistKey       = "maxMissionDistance";

    // Defaults: battery flight time unknown until a technician sets it after test flights
    constexpr int kDefaultBatteryMinutes    = 0;
    constexpr int kDefaultMaxAltitude       = 120;  // metres above the takeoff point
    constexpr int kDefaultMaxDistance       = 1000; // metres from the takeoff point

    // Flight modes a Basic-mode pilot can pick in the flight mode menu (ArduCopter).
    // Everything else is hidden. Stabilize is hidden on purpose: taking off in Stabilize
    // with a slow throttle-up is what nearly flipped the F960.
    // Shown: Loiter, Altitude Hold, Auto, RTL, Land
    constexpr const char *kBasicHiddenCopterModes =
        "Stabilize,Acro,Guided,Circle,Drift,Sport,Flip,Autotune,Position Hold,Brake,Throw,"
        "Avoid ADSB,Guided No GPS,Smart RTL,Flow Hold,Follow,ZigZag,SystemID,AutoRotate,AutoRTL,Turtle";
}

/*===========================================================================*/

CustomFlyViewOptions::CustomFlyViewOptions(bool basicMode, QGCOptions *options, QObject *parent)
    : QGCFlyViewOptions(options, parent)
    , _basicMode(basicMode)
{
}

CustomOptions::CustomOptions(bool basicMode, QObject *parent)
    : QGCOptions(parent)
    , _basicMode(basicMode)
    , _flyViewOptions(new CustomFlyViewOptions(basicMode, this, this))
{
}

/*===========================================================================*/

CustomPlugin::CustomPlugin(QObject *parent)
    : QGCCorePlugin(parent)
{
    QSettings settings;
    settings.beginGroup(kSettingsGroup);
    _basicMode = !settings.value(kAdvancedKey, false).toBool();
    settings.endGroup();

    qCDebug(CustomLog) << "Starting in" << (_basicMode ? "Basic" : "Advanced") << "mode";

    _options = new CustomOptions(_basicMode, this);

    // QGC's built-in "advanced UI" flag follows our mode
    _showAdvancedUI = !_basicMode;
}

QGCCorePlugin *CustomPlugin::instance()
{
    return _customPluginInstance();
}

/*---------------------------------------------------------------------------*/
// Settings

void CustomPlugin::adjustSettingMetaData(const QString &settingsGroup, FactMetaData &metaData, bool &userVisible)
{
    QGCCorePlugin::adjustSettingMetaData(settingsGroup, metaData, userVisible);

    const QString name = metaData.name();

    // Both modes: plans made without a drone connected are for an ArduPilot multirotor
    if (settingsGroup == QLatin1String(AppSettings::settingsGroup)) {
        if (name == QLatin1String("offlineEditingFirmwareClass")) {
            metaData.setRawDefaultValue(QGCMAVLink::FirmwareClassArduPilot);
        } else if (name == QLatin1String("offlineEditingVehicleClass")) {
            metaData.setRawDefaultValue(QGCMAVLink::VehicleClassMultiRotor);
        }
    }

    if (!_basicMode) {
        return;
    }

    // Basic mode: fixed values the pilot cannot change (hidden settings use their default value)
    if (settingsGroup == QLatin1String(AppSettings::settingsGroup)) {
        if (name == QLatin1String("useChecklist") || name == QLatin1String("enforceChecklist")) {
            metaData.setRawDefaultValue(true);
            userVisible = false;
        } else if (name == QLatin1String("enableMultiVehiclePanel") || name == QLatin1String("virtualJoystick")) {
            metaData.setRawDefaultValue(false);
            userVisible = false;
        } else if (name == QLatin1String("offlineEditingFirmwareClass") || name == QLatin1String("offlineEditingVehicleClass")) {
            userVisible = false;
        }
    } else if (settingsGroup == QLatin1String(FlightModeSettings::settingsGroup)) {
        if (name == QLatin1String("apmHiddenFlightModesMultiRotor")) {
            metaData.setRawDefaultValue(QString::fromLatin1(kBasicHiddenCopterModes));
            userVisible = false;
        } else if (name == QLatin1String("requireModeChangeConfirmation")) {
            metaData.setRawDefaultValue(true);
            userVisible = false;
        }
    } else if (settingsGroup == QLatin1String(PlanViewSettings::settingsGroup)) {
        if (name == QLatin1String("takeoffItemNotRequired")) {
            // Every mission must start with a takeoff
            metaData.setRawDefaultValue(false);
            userVisible = false;
        }
    }
}

QString CustomPlugin::showAdvancedUIMessage() const
{
    return tr("Advanced mode is for technicians. Use the mode button in the main menu and enter the technician PIN.");
}

/*---------------------------------------------------------------------------*/
// Plan view: Basic mode offers Waypoints and Survey only

QVariantList CustomPlugin::complexMissionItemNames(Vehicle *vehicle)
{
    QVariantList items = QGCCorePlugin::complexMissionItemNames(vehicle);
    if (!_basicMode) {
        return items;
    }

    QVariantList basicItems;
    for (const QVariant &item : std::as_const(items)) {
        if (item.toMap().value(QStringLiteral("canonicalName")).toString() == QLatin1String(SurveyComplexItem::canonicalName)) {
            basicItems.append(item);
        }
    }
    return basicItems;
}

QList<PlanCreator *> CustomPlugin::planCreators(PlanMasterController *planMasterController)
{
    QList<PlanCreator *> creators = QGCCorePlugin::planCreators(planMasterController);
    if (!_basicMode) {
        return creators;
    }

    QList<PlanCreator *> basicCreators;
    for (PlanCreator *creator : std::as_const(creators)) {
        if (qobject_cast<SurveyPlanCreator *>(creator) || qobject_cast<BlankPlanCreator *>(creator)) {
            basicCreators.append(creator);
        } else {
            creator->deleteLater();
        }
    }
    return basicCreators;
}

/*---------------------------------------------------------------------------*/
// QML engine

QQmlApplicationEngine *CustomPlugin::createQmlApplicationEngine(QObject *parent)
{
    _qmlEngine = QGCCorePlugin::createQmlApplicationEngine(parent);

    _urlInterceptor = new CustomOverrideInterceptor(_basicMode);
    _qmlEngine->addUrlInterceptor(_urlInterceptor);

    return _qmlEngine;
}

void CustomPlugin::destroyQmlApplicationEngine(QQmlApplicationEngine *qmlEngine)
{
    if (qmlEngine && (qmlEngine == _qmlEngine)) {
        qmlEngine->removeUrlInterceptor(_urlInterceptor);
        delete _urlInterceptor;
        _urlInterceptor = nullptr;
        _qmlEngine = nullptr;
    }

    QGCCorePlugin::destroyQmlApplicationEngine(qmlEngine);
}

/*---------------------------------------------------------------------------*/
// Technician PIN and mode switching

bool CustomPlugin::_pinFormatValid(const QString &pin)
{
    static const QRegularExpression pinRegex(QStringLiteral("^[0-9]{4,8}$"));
    return pinRegex.match(pin).hasMatch();
}

QString CustomPlugin::_hashPin(const QString &pin, const QByteArray &salt)
{
    QCryptographicHash hash(QCryptographicHash::Sha256);
    hash.addData(salt);
    hash.addData(pin.toUtf8());
    return QString::fromLatin1(hash.result().toHex());
}

bool CustomPlugin::pinIsSet() const
{
    QSettings settings;
    settings.beginGroup(kSettingsGroup);
    return !settings.value(kPinHashKey).toString().isEmpty();
}

bool CustomPlugin::setPin(const QString &pin)
{
    if (!_pinFormatValid(pin)) {
        return false;
    }

    QByteArray salt(16, Qt::Uninitialized);
    QRandomGenerator::system()->fillRange(reinterpret_cast<quint32 *>(salt.data()), salt.size() / static_cast<int>(sizeof(quint32)));

    QSettings settings;
    settings.beginGroup(kSettingsGroup);
    settings.setValue(kPinSaltKey, QString::fromLatin1(salt.toHex()));
    settings.setValue(kPinHashKey, _hashPin(pin, salt));
    settings.endGroup();
    settings.sync();

    emit pinIsSetChanged();
    return true;
}

bool CustomPlugin::checkPin(const QString &pin) const
{
    QSettings settings;
    settings.beginGroup(kSettingsGroup);
    const QString savedHash = settings.value(kPinHashKey).toString();
    const QByteArray salt = QByteArray::fromHex(settings.value(kPinSaltKey).toString().toLatin1());
    settings.endGroup();

    if (savedHash.isEmpty() || !_pinFormatValid(pin)) {
        return false;
    }
    return _hashPin(pin, salt) == savedHash;
}

int CustomPlugin::_readLimit(const char *key, int defaultValue)
{
    QSettings settings;
    settings.beginGroup(kSettingsGroup);
    return qMax(0, settings.value(key, defaultValue).toInt());
}

void CustomPlugin::_writeLimit(const char *key, int value)
{
    QSettings settings;
    settings.beginGroup(kSettingsGroup);
    settings.setValue(key, qMax(0, value));
    settings.endGroup();
    emit pilotLimitsChanged();
}

int CustomPlugin::batteryFlightMinutes() const  { return _readLimit(kBatteryMinKey, kDefaultBatteryMinutes); }
int CustomPlugin::maxMissionAltitude() const    { return _readLimit(kMaxAltKey, kDefaultMaxAltitude); }
int CustomPlugin::maxMissionDistance() const    { return _readLimit(kMaxDistKey, kDefaultMaxDistance); }
void CustomPlugin::setBatteryFlightMinutes(int minutes) { _writeLimit(kBatteryMinKey, minutes); }
void CustomPlugin::setMaxMissionAltitude(int meters)    { _writeLimit(kMaxAltKey, meters); }
void CustomPlugin::setMaxMissionDistance(int meters)    { _writeLimit(kMaxDistKey, meters); }

void CustomPlugin::requestModeChange(bool advanced)
{
    QSettings settings;
    settings.beginGroup(kSettingsGroup);
    settings.setValue(kAdvancedKey, advanced);
    settings.endGroup();
    settings.sync();

    // Restart happens in cleanup(), when QGC has finished shutting down
    _restartPending = (advanced == _basicMode);
    qCDebug(CustomLog) << "Mode change requested. Advanced:" << advanced << "restart pending:" << _restartPending;
}

void CustomPlugin::cleanup()
{
    QGCCorePlugin::cleanup();

    if (!_restartPending) {
        return;
    }
    _restartPending = false;

    QStringList args = QCoreApplication::arguments().mid(1);
    // The old copy may still be closing; let the new one start anyway
    if (!args.contains(QStringLiteral("--allow-multiple"))) {
        args.append(QStringLiteral("--allow-multiple"));
    }
    if (!QProcess::startDetached(QCoreApplication::applicationFilePath(), args)) {
        qCWarning(CustomLog) << "Restart failed. Start the program again by hand.";
    }
}

/*===========================================================================*/

CustomOverrideInterceptor::CustomOverrideInterceptor(bool basicMode)
    : QQmlAbstractUrlInterceptor()
    , _basicMode(basicMode)
{
}

QUrl CustomOverrideInterceptor::intercept(const QUrl &url, QQmlAbstractUrlInterceptor::DataType type)
{
    if ((type != QQmlAbstractUrlInterceptor::QmlFile) && (type != QQmlAbstractUrlInterceptor::UrlString)) {
        return url;
    }
    if (url.scheme() != QStringLiteral("qrc")) {
        return url;
    }

    const QString origPath = url.path();
    if (origPath.startsWith(QStringLiteral("/Custom"))) {
        // Already an override (covers /Custom and /CustomBasic)
        return url;
    }

    auto overrideUrl = [&origPath](const QString &prefix) -> QUrl {
        if (!QFile::exists(QStringLiteral(":") + prefix + origPath)) {
            return QUrl();
        }
        QUrl result;
        result.setScheme(QStringLiteral("qrc"));
        result.setPath(prefix + origPath);
        return result;
    };

    if (_basicMode) {
        const QUrl basicUrl = overrideUrl(QStringLiteral("/CustomBasic"));
        if (basicUrl.isValid()) {
            return basicUrl;
        }
    }

    const QUrl alwaysUrl = overrideUrl(QStringLiteral("/Custom"));
    if (alwaysUrl.isValid()) {
        return alwaysUrl;
    }

    return url;
}
