//
//  MRAID.swift
//  RevJetSDK
//
//  Created by Yulian Baranetskyy on 03.03.2025.
//

import Foundation

/// The `MRAID` struct provides functionality to manage MRAID (Mobile Rich Media Ad Interface Definitions) compliance
/// for mobile ad SDKs. It includes definitions for view states, placement types, and a JavaScript script that
/// initializes the MRAID environment and handles ad interactions.
package struct MRAID {

  /// Represents the possible states of an MRAID ad view.
  package enum ViewState: String {
    /// The ad is currently loading its content.
    case loading
    /// The ad is in its default state (e.g., collapsed or inline).
    case `default`
    /// The ad is expanded to occupy more screen space.
    case expanded
    /// The ad is hidden (e.g., after being closed).
    case hidden
  }

  /// Represents the placement type of an MRAID ad.
  package enum PlacementType: String {
    /// The ad is displayed inline within the content of the app.
    case inline
    /// The ad is displayed as an interstitial (full-screen).
    case interstitial
  }

  /// A static JavaScript script that initializes the MRAID environment and provides the necessary API
  /// for MRAID-compliant ad interactions.
  static var script: String {
    """
    /* MRAID */
    window.MRAID_ENV = {
        version: '3.0',
        sdk: '\(RevJetSDK.self)',
        sdkVersion: '\(RevJetSDK.version)',
        appId: '\(RevJetSDK.hostAppBundleID)',
        ifa: '\(RevJetSDK.advertisingIdentifier)',
        limitAdTracking: \(RevJetSDK.isIFAAuthorized),
        coppa: \(RevJetSDK.isCOPPACompliant)
    };

    window.mraid = (function() {
        // Constants
        const EVENTS = {
            ERROR: 'error',
            INFO: 'info',
            READY: 'ready',
            STATECHANGE: 'stateChange',
            EXPOSURECHANGE: 'exposureChange',
            VIEWABLECHANGE: 'viewableChange'
        };

        const STATES = {
            LOADING: 'loading',
            DEFAULT: 'default',
            EXPANDED: 'expanded',
            HIDDEN: 'hidden',
            RESIZED: 'resized'
        };

        const PLACEMENT_TYPES = {
            UNKNOWN: 'unknown',
            INLINE: 'inline',
            INTERSTITIAL: 'interstitial'
        };

        // State variables
        let state = STATES.LOADING;
        let placementType = PLACEMENT_TYPES.UNKNOWN;
        let screenSize = {};
        let supportProperties = {
            sms: false,
            tel: false,
            calendar: false,
            storePicture: false,
            inlineVideo: false
        };
        let lastExposureData = null;

        // Utility functions
        const contains = function(value, array) {
            return array.includes(value);
        };

        const logDebug = function(message) {
            window.webkit.messageHandlers.\(WebBasedTagEvent.logDebug.rawValue).postMessage(message);
        };

        // EventListeners class
        class EventListeners {
            constructor(event) {
                this.event = event;
                this.listeners = [];
                logDebug(`🟢 Created EventListeners for event: ${event}`);
            }

            add(listener) {
                this.listeners.push(listener);
                logDebug(`🟢 Added listener: ${listener} for event: ${this.event}, listeners: ${this.listeners.length}`);

                // Fire the following events almost immediately, as they might have been dispatched before the listeners were added
                if (this.event === EVENTS.READY && state !== STATES.LOADING) {
                    logDebug(`🟢 Firing an ${this.event} event`);
                    window.setTimeout(() => listener(), 0);
                } else if (this.event === EVENTS.EXPOSURECHANGE && lastExposureData != null) {
                    logDebug(`🟢 Firing an ${this.event} event: ${JSON.stringify(lastExposureData)}`);
                    const { exposedPercentage, visibleRectangle, occlusionRectangles } = lastExposureData;
                    window.setTimeout(() => listener(exposedPercentage, visibleRectangle, occlusionRectangles), 0);
                }
            }

            remove(listener) {
                this.listeners = this.listeners.filter(l => l !== listener);
                logDebug(`🟢 Removing listener: ${listener} for event: ${this.event}, listeners: ${this.listeners.length}`);
            }

            removeAll() {
                logDebug(`🟢 Removing all listeners for event: ${this.event}`);
                this.listeners = [];
            }

            broadcast(...args) {
                logDebug(`✅ Broadcasting event: ${this.event}, listeners: ${this.listeners.length}`);
                for (const listener of this.listeners) {
                    try {
                        listener(...args);
                    } catch (e) {
                        logDebug(`🔴 Error broadcasting event: ${this.event}, error: ${e.message}`);
                    }
                }
            }
        }

        // Event broadcasting
        const listeners = new Map();

        const broadcastEvent = function(event, ...args) {
            logDebug(`Attempting to broadcast event: "${event}". Active events: ${Array.from(listeners.keys()).join(',')}`);
            if (listeners.has(event)) {
                logDebug(`🟢 Listener found for event: ${event}, args: ${JSON.stringify(args)}`);
                listeners.get(event).broadcast(...args);
            } else {
                logDebug(`🔴 No listener for event: ${event}, args: ${JSON.stringify(args)}`);
            }
        };

        // Change handlers
        const changeHandlers = {
            state: function(val) {
                if (state === STATES.LOADING) {
                    broadcastEvent(EVENTS.INFO, 'Native SDK initialized.');
                }
                state = val;
                broadcastEvent(EVENTS.INFO, 'Set state to ' + JSON.stringify(val));
                broadcastEvent(EVENTS.STATECHANGE, state);
            },

            placementType: function(val) {
                broadcastEvent(EVENTS.INFO, 'Set placementType to ' + JSON.stringify(val));
                placementType = val;
            },

            sizeChange: function(val) {
                broadcastEvent(EVENTS.INFO, 'Set screenSize to ' + JSON.stringify(val));
                for (const key in val) {
                    if (val.hasOwnProperty(key)) screenSize[key] = val[key];
                }
            },

            supports: function(val) {
                broadcastEvent(EVENTS.INFO, 'Set supports to ' + JSON.stringify(val));
                supportProperties = val;
            }
        };

        // Fire change event
        const fireChangeEvent = function(properties) {
            logDebug(`Firing change event with properties: ${JSON.stringify(properties)}`);
            for (const p in properties) {
                if (properties.hasOwnProperty(p)) {
                    const handler = changeHandlers[p];
                    if (handler) {
                        handler(properties[p]);
                    } else {
                        logDebug(`🔴 No handler found for property: ${p}`);
                    }
                }
            }
        };

        // Public API
        return {
            getVersion: function() {
                logDebug(`🟢 Ad asked for a version`);
                return '3.0';
            },

            getState: function() {
                logDebug(`🟢 Ad asked for a state: ${state}`);
                return state;
            },

            open: function(url) {
                logDebug(`🟢 Ad requested to open URL: ${url}`);
                window.webkit.messageHandlers.\(WebBasedTagEvent.onClick.rawValue).postMessage(url);
            },

            close: function() {
                logDebug(`🟢 Ad requested to close`);
                window.webkit.messageHandlers.\(WebBasedTagEvent.close.rawValue).postMessage({});
            },

            setSupports: function(sms, tel, calendar, storePicture, inlineVideo) {
                logDebug(`🟢 Ad set supports: sms=${sms}, tel=${tel}, calendar=${calendar}, storePicture=${storePicture}, inlineVideo=${inlineVideo}`);
                supportProperties = {
                    sms: sms,
                    tel: tel,
                    calendar: calendar,
                    storePicture: storePicture,
                    inlineVideo: inlineVideo
                };
            },

            useCustomClose: function() {
                logDebug(`🟢 Ad requested to use custom close`);
            },

            setScreenSize: function(width, height) {
                if (typeof width === 'number' && typeof height === 'number') {
                    screenSize = { width, height };
                    logDebug(`🟢 Ad set screen size to: ${JSON.stringify(screenSize)}`);
                    broadcastEvent(EVENTS.INFO, 'Set screen size to ' + JSON.stringify(screenSize));
                } else {
                    logDebug(`🔴 Invalid screen size values: width=${width}, height=${height}`);
                    broadcastEvent(EVENTS.ERROR, 'Invalid screen size values.', 'setScreenSize');
                }
            },

            addEventListener: function(event, listener) {
                if (!event || !listener) {
                    logDebug(`🔴 Both event and listener are required for addEventListener`);
                    broadcastEvent(EVENTS.ERROR, 'Both event and listener are required.', 'addEventListener');
                } else if (!contains(event, Object.values(EVENTS))) {
                    logDebug(`🔴 Unknown MRAID event: ${event}`);
                    broadcastEvent(EVENTS.ERROR, 'Unknown MRAID event: ' + event, 'addEventListener');
                } else {
                    if (!listeners.has(event)) {
                        logDebug(`🟢 Creating new EventListeners for event: ${event}`);
                        listeners.set(event, new EventListeners(event));
                    }
                    listeners.get(event).add(listener);
                    logDebug(`🟢 Listener added for "${event}". Active events: ${Array.from(listeners.keys()).join(',')}`);
                }
            },

            removeEventListener: function(event, listener) {
                if (!event) {
                    logDebug(`🔴 Event is required for removeEventListener`);
                    broadcastEvent(EVENTS.ERROR, 'Event is required.', 'removeEventListener');
                    return;
                }

                if (listener) {
                    if (listeners.has(event)) {
                        listeners.get(event).remove(listener);
                    } else {
                        logDebug(`🔴 Listener not currently registered for event: ${event}`);
                        broadcastEvent(EVENTS.ERROR, 'Listener not currently registered for event.', 'removeEventListener');
                        return;
                    }
                } else if (listeners.has(event)) {
                    listeners.get(event).removeAll();
                }

                if (listeners.has(event) && listeners.get(event).listeners.length === 0) {
                    logDebug(`🟢 Deleting event from listeners map: ${event}`);
                    listeners.delete(event);
                }

                logDebug(`🟢 Removed listener for "${event}". Active events: ${Array.from(listeners.keys()).join(',')}`);
            },

            /** @private */
            _fireChangeEvent: function(properties) {
                logDebug(`🟢 Firing change event with properties: ${JSON.stringify(properties)}`);
                fireChangeEvent(properties);
            },

            /**
             * `occlusionRectangles` is not implemented as it is not needed at this time
             * @private
             */
            _notifyExposureChangeEvent: function(properties) {
                const { exposedPercentage, visibleRectangle, occlusionRectangles } = properties;
                lastExposureData = { exposedPercentage, visibleRectangle, occlusionRectangles };

                logDebug(`🟢 Host fired a exposure change event, exposedPercentage: ${exposedPercentage}, visibleRectangle: ${JSON.stringify(visibleRectangle)}, occlusionRectangles: ${JSON.stringify(occlusionRectangles)}`);
                broadcastEvent(EVENTS.EXPOSURECHANGE, exposedPercentage, visibleRectangle, occlusionRectangles);
            },

            /** @private */
            _notifyReadyEvent: function() {
                logDebug(`🟢 Host fired a '${EVENTS.READY}' event`);
                broadcastEvent(EVENTS.READY);
            }
        };
    })();

    // Call onMRAIDInit when script is loaded
    window.webkit.messageHandlers.\(WebBasedTagEvent.onMRAIDInit.rawValue).postMessage({});
    """
  }
}
