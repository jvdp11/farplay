import QtCore
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Dialogs

import org.streetpea.chiaking

import "controls" as C

DialogView {
    enum Console {
        PS4,
        PS5
    }
    property int selectedConsole: SettingsDialog.Console.PS5
    property bool quitControllerMapping: true
    // The width kept for a setting's name where rows are laid out one by one.
    readonly property real labelColumn: Math.round(220 * root.ui)
    id: dialog
    title: qsTr("Settings")
    description: ""
    hints: [
        { key: "←", pad: "←", text: qsTr("Sections") },
        { key: "PgUp", pad: "L1", text: qsTr("Previous") },
        { key: "PgDn", pad: "R1", text: qsTr("Next") },
        { key: "Ctrl+R", pad: "menu", text: qsTr("Reset section") }
    ].concat(Chiaki.controllers.length > 0 ? [] : [{ key: "/", text: qsTr("Search") }])
    // Opens on the list of sections, like a console's settings.
    property bool openedOnce: false
    StackView.onActivated: {
        if (openedOnce)
            return;
        openedOnce = true;
        Qt.callLater(() => sections.forceActiveFocus(Qt.TabFocusReason));
    }
    buttonVisible: false
    Component.onCompleted: {
        collectDefaultLabels();
        // For screenshots: CHIAKI_NG_LOOK=settings:3 opens the fourth section,
        // and further parts act on it, as in settings:2:quality=0:focus=1.
        if (lookView.startsWith("settings:")) {
            const parts = lookView.split(":");
            bar.currentIndex = parseInt(parts[1]);
            for (let i = 2; i < parts.length; ++i)
                lookAction(parts[i].split("=")[0], parts[i].split("=")[1] || "");
        }
        if (lookView === "about")
            Qt.callLater(aboutDialog.open);
    }
    // Runs once the page has settled and taken its opening focus.
    function lookLater(action) {
        lookTimer.actions.push(action);
        lookTimer.start();
    }
    function lookAction(name, value) {
        switch (name) {
        case "console": selectedConsole = parseInt(value); break;
        case "quality": applyQuality(parseInt(value)); break;
        case "focus": lookLater(focusCurrentTabFirstItem); break;
        case "search": searchField.text = value; lookLater(() => searchField.forceActiveFocus(Qt.ShortcutFocusReason)); break;
        case "go": searchField.text = value; lookLater(() => { if (searchResults.length) goToSetting(searchResults[0]); }); break;
        case "poke":
            // A few settings off their defaults, to show how that looks.
            Chiaki.settings.disconnectAction = 0;
            Chiaki.settings.streamerMode = true;
            Chiaki.settings.streamMenuShortcut2 = 0;
            Chiaki.settings.hideCursor = false;
            Chiaki.settings.windowType = 2;
            Chiaki.settings.fpsLocalPS5 = 30;
            Chiaki.settings.bitrateRemotePS5 = 22000;
            Chiaki.settings.audioVolume = 64;
            Chiaki.settings.audioBufferSize = 3 * 1920;
            Chiaki.settings.showStreamStats = true;
            Chiaki.settings.wifiDroppedNotif = 10;
            Chiaki.settings.dpadTouchIncrement = 200;
            Chiaki.settings.dpadTouchShortcut3 = 3;
            Chiaki.settings.rumbleHapticsIntensity = 5;
            Chiaki.settings.portGuessCount = 20;
            break;
        case "reset": lookLater(resetSection); break;
        case "doreset": lookLater(resetSectionNow); break;
        case "open":
            const value2 = lookView.split("page=")[1] || "";
            lookLater(() => {
                switch (value) {
                case "placebo": root.showPlaceboSettingsDialog(); break;
                case "color": root.showPlaceboColorMappingDialog(); break;
                case "display": root.showDisplaySettingsDialog(); break;
                case "mapping": root.showControllerMappingDialog(); break;
                case "profile": root.showProfileDialog(); break;
                case "pin": root.showConsolePinDialog(0); break;
                case "psn": root.showPSNTokenDialog("", false); break;
                case "lookup": stack.push(Qt.createComponent("PSNLoginDialog.qml"), { login: false, callback: () => {} }); break;
                case "compile": {
                    // Compiles a page without showing it, since showing this one opens a browser.
                    const page = Qt.createComponent(value2 + ".qml");
                    console.log("qrc: compile", value2, page.status === Component.Ready ? "fine" : page.errorString());
                    break;
                }
                case "key": keyDialog.show({ value: 0, callback: () => {}, mappingIndex: 0 }); break;
                case "capture": controllerMappingDialog.open(); break;
                case "steam": steamControllerMappingDialog.open(); break;
                }
            });
            break;
        }
    }

    // Stream quality in one choice. Resolutions count 1 (360p) to 4 (1080p),
    // bitrates are in Mbps, and the render preset is its index in Video.
    function qualityPreset(which, ps5) {
        if (ps5) {
            switch (which) {
            case 0: return { resLocal: 4, rateLocal: 30, resRemote: 4, rateRemote: 15, render: 2, direct: false };
            case 1: return { resLocal: 4, rateLocal: 15, resRemote: 3, rateRemote: 10, render: 1, direct: false };
            default: return { resLocal: 3, rateLocal: 10, resRemote: 2, rateRemote: 6, render: 0, direct: true };
            }
        }
        // A PS4 that isn't a Pro stops at 720p, so its presets do too.
        switch (which) {
        case 0: return { resLocal: 3, rateLocal: 15, resRemote: 3, rateRemote: 10, render: 2, direct: false };
        case 1: return { resLocal: 3, rateLocal: 10, resRemote: 2, rateRemote: 6, render: 1, direct: false };
        default: return { resLocal: 2, rateLocal: 6, resRemote: 2, rateRemote: 4, render: 0, direct: true };
        }
    }
    // The bitrate a resolution gets when its setting is 0, in Mbps.
    function defaultBitrate(resolution) {
        return [0, 2, 6, 10, 15][resolution] || 0;
    }
    function qualityMatches(which) {
        const ps5 = selectedConsole == SettingsDialog.Console.PS5;
        const quality = qualityPreset(which, ps5);
        const settings = Chiaki.settings;
        const suffix = ps5 ? "PS5" : "PS4";
        for (const place of ["Local", "Remote"]) {
            const resolution = settings["resolution" + place + suffix];
            if (resolution !== quality["res" + place])
                return false;
            if (settings["fps" + place + suffix] !== 60)
                return false;
            const rate = settings["bitrate" + place + suffix] / 1000 || defaultBitrate(resolution);
            if (rate !== quality["rate" + place])
                return false;
            // H265 with or without HDR; the presets leave that choice alone.
            if (ps5 && settings["codec" + place + suffix] < 1)
                return false;
        }
        if (settings.videoPreset !== quality.render)
            return false;
        return !quality.direct || settings.directFrameMapping;
    }
    readonly property int currentQuality: qualityMatches(0) ? 0 : qualityMatches(1) ? 1 : qualityMatches(2) ? 2 : -1
    function applyQuality(which) {
        const ps5 = selectedConsole == SettingsDialog.Console.PS5;
        const quality = qualityPreset(which, ps5);
        const settings = Chiaki.settings;
        const suffix = ps5 ? "PS5" : "PS4";
        for (const place of ["Local", "Remote"]) {
            const resolution = quality["res" + place];
            const rate = quality["rate" + place];
            settings["resolution" + place + suffix] = resolution;
            settings["fps" + place + suffix] = 60;
            settings["bitrate" + place + suffix] = rate === defaultBitrate(resolution) ? 0 : rate * 1000;
            if (ps5 && settings["codec" + place + suffix] < 1)
                settings["codec" + place + suffix] = 1;
        }
        settings.videoPreset = quality.render;
        Chiaki.window.videoPreset = [ChiakiWindow.VideoPreset.Fast, ChiakiWindow.VideoPreset.Default, ChiakiWindow.VideoPreset.HighQuality][quality.render];
        // Like the Frame Delivery setting itself, this takes a restart.
        if (quality.direct && !settings.directFrameMapping) {
            settings.directFrameMapping = true;
            if (settings.restartApplication())
                Qt.quit();
        }
    }
    function qualityHelp(which) {
        const ps5 = selectedConsole == SettingsDialog.Console.PS5;
        const quality = qualityPreset(which, ps5);
        const lines = [0, 360, 540, 720, 1080];
        const what = [
            qsTr("The sharpest picture, with the High Quality renderer. Needs a fast, steady network and a capable graphics card."),
            qsTr("A clean picture that holds up on ordinary Wi-Fi, with the Default renderer."),
            qsTr("Gives up sharpness for response: a lighter stream, the Fast renderer, and frames shown as soon as they are decoded (Farplay restarts if that has to change).")
        ][which];
        return what + " " + qsTr("%1: %2p at %3 Mbps at home, %4p at %5 Mbps away.")
            .arg(ps5 ? "PS5" : "PS4").arg(lines[quality.resLocal]).arg(quality.rateLocal).arg(lines[quality.resRemote]).arg(quality.rateRemote);
    }

    readonly property var settingsFlicks: [generalFlick, videoFlick, streamFlick, audiowifiFlick, consolesFlick, keysFlick, controllersFlick, remoteFlick, configFlick]
    function walkItems(item, visit) {
        const items = item.children;
        for (let i = 0; i < items.length; ++i) {
            visit(items[i], items, i);
            walkItems(items[i], visit);
        }
    }

    // The "Default: …" notes of each section, which know whether their
    // setting is off its default and how to put it back.
    property var defaultLabels: []
    function collectDefaultLabels() {
        const all = [];
        for (let section = 0; section < settingsFlicks.length; ++section) {
            const found = [];
            walkItems(settingsFlicks[section].contentItem, (item) => {
                if (item.isDefaultLabel === true)
                    found.push(item);
            });
            all.push(found);
        }
        defaultLabels = all;
    }
    readonly property bool sectionResettable: {
        const labels = defaultLabels[bar.currentIndex] || [];
        for (let i = 0; i < labels.length; ++i)
            if (labels[i].changed)
                return true;
        return false;
    }
    function resetSectionNow() {
        const labels = defaultLabels[bar.currentIndex] || [];
        let restart = false;
        for (let i = 0; i < labels.length; ++i) {
            if (!labels[i].changed)
                continue;
            restart = restart || labels[i].restarts;
            labels[i].reset();
        }
        if (restart && Chiaki.settings.restartApplication())
            Qt.quit();
    }
    function resetSection() {
        if (!sectionResettable)
            return;
        const labels = defaultLabels[bar.currentIndex] || [];
        let count = 0;
        let restart = false;
        for (let i = 0; i < labels.length; ++i) {
            if (!labels[i].changed)
                continue;
            ++count;
            restart = restart || labels[i].restarts;
        }
        let text = (count === 1 ? qsTr("Put 1 setting in this section back to its default?")
                                : qsTr("Put %1 settings in this section back to their defaults?").arg(count))
            + "\n" + qsTr("Anything without a known default stays as it is.");
        if (restart)
            text += "\n" + qsTr("Farplay restarts to apply this.");
        root.showConfirmDialog(qsTr("Reset %1").arg(bar.currentItem.text), text, resetSectionNow);
    }

    // Every setting by name, for the search field: built once, on first use.
    property var searchIndex: null
    function plainLabel(item) {
        return item && item.isDefaultLabel === undefined && item.help === undefined
            && item.elide !== undefined && typeof item.text === "string" && item.text !== "";
    }
    function settingName(control) {
        if (control.searchName)
            return control.searchName;
        // A button or a switch belongs to the label right before it; a row of
        // fields shares the label that starts the row.
        const single = control.checkable !== undefined;
        let level = control;
        for (let depth = 0; depth < 2 && level.parent; ++depth) {
            const items = level.parent.children;
            let at = -1;
            for (let i = 0; i < items.length; ++i)
                if (items[i] === level)
                    at = i;
            for (let i = at - 1; i >= 0 && i >= at - 6; --i) {
                if (plainLabel(items[i]))
                    return items[i].text;
                if (single || depth > 0 || items[i].isDefaultLabel === true)
                    break;
            }
            level = level.parent;
        }
        return typeof control.text === "string" ? control.text : "";
    }
    function buildSearchIndex() {
        const entries = [];
        const byKey = {};
        for (let section = 0; section < settingsFlicks.length; ++section) {
            const sectionName = bar.itemAt(section).text;
            walkItems(settingsFlicks[section].contentItem, (item) => {
                if (typeof item.help !== "string")
                    return;
                const name = settingName(item);
                if (!name)
                    return;
                const key = section + "\n" + name;
                let entry = byKey[key];
                if (!entry) {
                    entry = { name: name, section: section, sectionName: sectionName, controls: [], text: (name + " " + sectionName).toLowerCase() };
                    byKey[key] = entry;
                    entries.push(entry);
                }
                entry.controls.push(item);
                entry.text += " " + (item.help + " " + (typeof item.text === "string" ? item.text : "")).toLowerCase();
            });
        }
        searchIndex = entries;
    }
    readonly property string searchQuery: searchField.text.trim().toLowerCase()
    readonly property bool searching: searchQuery !== ""
    readonly property var searchResults: {
        if (!searching || !searchIndex)
            return [];
        const terms = searchQuery.split(/\s+/);
        const inName = [];
        const elsewhere = [];
        for (let i = 0; i < searchIndex.length; ++i) {
            const entry = searchIndex[i];
            if (!terms.every(term => entry.text.includes(term)))
                continue;
            if (terms.every(term => entry.name.toLowerCase().includes(term)))
                inName.push(entry);
            else
                elsewhere.push(entry);
        }
        return inName.concat(elsewhere).slice(0, 40);
    }
    onSearchingChanged: {
        if (searching && !searchIndex)
            buildSearchIndex();
    }
    function focusSearch() {
        searchField.forceActiveFocus(Qt.ShortcutFocusReason);
        searchField.selectAll();
    }
    function goToSetting(entry) {
        searchField.text = "";
        bar.currentIndex = entry.section;
        // The section has to be showing before one of its controls can take the focus.
        Qt.callLater(() => {
            let control = null;
            for (let i = 0; i < entry.controls.length && !control; ++i)
                if (entry.controls[i].visible && entry.controls[i].enabled)
                    control = entry.controls[i];
            if (!control) {
                focusCurrentTabFirstItem();
                return;
            }
            control.forceActiveFocus(Qt.TabFocusReason);
            ensureItemVisibleInFlick(activeSettingsFlick(), control);
        });
    }
    function flickContainsItem(flick, item) {
        let current = item;
        while (current) {
            if (current === flick || current === flick.contentItem)
                return true;
            current = current.parent;
        }
        return false;
    }
    function flickVisibilityTarget(flick, item) {
        let current = item;
        while (current && current !== flick && current !== flick.contentItem) {
            if (current.parent === flick.contentItem)
                return current;
            if (current.parent && current.parent.parent === flick.contentItem)
                return current;
            current = current.parent;
        }
        return item;
    }
    function ensureItemVisibleInFlick(flick, item) {
        if (!flick || !item || !flickContainsItem(flick, item))
            return;
        const target = flickVisibilityTarget(flick, item);
        const top = target.mapToItem(flick.contentItem, 0, 0).y;
        const bottom = top + target.height;
        if (top < flick.contentY)
            flick.contentY = top;
        else if (bottom > flick.contentY + flick.height)
            flick.contentY = bottom - flick.height;
    }
    function itemIsInsideNestedScrollable(flick, item) {
        let current = item ? item.parent : null;
        while (current && current !== flick && current !== flick.contentItem) {
            if (current.contentY !== undefined && current.contentHeight !== undefined && current !== flick)
                return true;
            current = current.parent;
        }
        return false;
    }
    function nestedScrollableTarget(flick, item) {
        let current = item;
        while (current && current !== flick && current !== flick.contentItem) {
            if (current.contentY !== undefined && current.contentHeight !== undefined && current !== flick)
                return current;
            current = current.parent;
        }
        return item;
    }
    function ensureActiveFocusVisible() {
        const flick = activeSettingsFlick();
        const window = dialog.Window.window;
        if (!flick || !window || !window.activeFocusItem)
            return;
        const target = itemIsInsideNestedScrollable(flick, window.activeFocusItem)
            ? nestedScrollableTarget(flick, window.activeFocusItem)
            : window.activeFocusItem;
        ensureItemVisibleInFlick(flick, target);
    }
    function scrollFlickKeepingItemVisible(flick, item, delta) {
        if (!flick || !item)
            return;
        const maxContentY = Math.max(0, flick.contentHeight - flick.height);
        if (maxContentY <= 0)
            return;
        flick.contentY = Math.max(0, Math.min(maxContentY, flick.contentY + delta));
    }
    function focusCurrentTabFirstItem() {
        let item = null;
        switch (bar.currentIndex) {
        case 0: item = disconnectAction; break;
        case 1: item = hwDecoderCombo; break;
        case 2: item = currentQuality === 2 ? qualityLowest : currentQuality === 1 ? qualityBalanced : qualityBest; break;
        case 3: item = audioOutDevice; break;
        case 4: item = registerNewButton; break;
        case 5: item = resetAllKeys; break;
        case 6: item = controllerMappingChange; break;
        case 7: item = firstRemoteFocusableItem(); break;
        case 8: item = profile; break;
        }
        if (item)
            item.forceActiveFocus(Qt.TabFocusReason);
    }
    function activeSettingsFlick() {
        switch (bar.currentIndex) {
        case 0: return generalFlick;
        case 1: return videoFlick;
        case 2: return streamFlick;
        case 3: return audiowifiFlick;
        case 4: return consolesFlick;
        case 5: return keysFlick;
        case 6: return controllersFlick;
        case 7: return remoteFlick;
        case 8: return configFlick;
        default: return null;
        }
    }

    function firstRemoteFocusableItem() {
        if (openPsnLogin.visible)
            return openPsnLogin;
        if (resetPsnTokens.visible)
            return resetPsnTokens;
        if (holePunchGuessingCheckbox.visible)
            return holePunchGuessingCheckbox;
        if (portGuessCountSlider.visible)
            return portGuessCountSlider;
        if (portGuessSocketSlider.visible)
            return portGuessSocketSlider;
        return remoteFlick;
    }
    // Options on the controller.
    Keys.onMenuPressed: resetSection()
    Keys.onPressed: (event) => {
        if (event.modifiers === Qt.ControlModifier && event.key === Qt.Key_F
                || event.key === Qt.Key_Slash && !(event.modifiers & ~Qt.ShiftModifier)) {
            focusSearch();
            event.accepted = true;
            return;
        }
        if (event.modifiers === Qt.ControlModifier && event.key === Qt.Key_R) {
            resetSection();
            event.accepted = true;
            return;
        }
        if (event.modifiers)
            return;
        switch (event.key) {
        case Qt.Key_Left:
            // Left out of a setting goes back to the list of sections.
            if (!sections.activeFocus) {
                sections.forceActiveFocus(Qt.TabFocusReason);
                event.accepted = true;
            }
            break;
        case Qt.Key_PageUp:
            bar.decrementCurrentIndex();
            event.accepted = true;
            break;
        case Qt.Key_PageDown:
            bar.incrementCurrentIndex();
            event.accepted = true;
            break;
        case Qt.Key_Up:
        {
            const flick = activeSettingsFlick();
            if (!flick || flick.contentHeight <= flick.height || flick.contentY <= 0.001)
                return;
            flick.flick(0, 500);
            event.accepted = true;
            break;
        }
        case Qt.Key_Down:
        {
            const flick = activeSettingsFlick();
            if (!flick || flick.contentHeight <= flick.height || flick.contentY >= flick.contentHeight - flick.height - 0.001)
                return;
            flick.flick(0, -500);
            event.accepted = true;
            break;
        }
        }
    }

    Item {
        // The sections run down the side. The tab bar stays as the keeper of
        // the current section, out of sight.
        // Finds a setting by name across all sections. It only takes the
        // focus from the pointer, Ctrl+F or "/", so the D-pad never lands in it.
        C.InputField {
            id: searchField
            anchors {
                top: parent.top
                left: parent.left
                topMargin: Math.round(24 * root.ui)
                leftMargin: Math.round(Math.max(32 * root.ui, dialog.width * 0.04))
            }
            width: Math.round(300 * root.ui)
            implicitHeight: Math.round(46 * root.ui)
            activeFocusOnTab: false
            placeholderText: qsTr("Search settings")
            font.pixelSize: Math.round(16 * root.ui)
            leftPadding: Math.round(42 * root.ui)
            onTextChanged: results.currentIndex = 0
            Keys.onPressed: (event) => {
                switch (event.key) {
                case Qt.Key_Down:
                    results.currentIndex = Math.min(results.count - 1, results.currentIndex + 1);
                    event.accepted = true;
                    break;
                case Qt.Key_Up:
                    results.currentIndex = Math.max(0, results.currentIndex - 1);
                    event.accepted = true;
                    break;
                case Qt.Key_Return:
                case Qt.Key_Enter:
                    if (dialog.searchResults.length)
                        dialog.goToSetting(dialog.searchResults[Math.max(0, results.currentIndex)]);
                    event.accepted = true;
                    break;
                case Qt.Key_Escape:
                    text = "";
                    sections.forceActiveFocus(Qt.TabFocusReason);
                    event.accepted = true;
                    break;
                }
            }

            // A magnifying glass, drawn so it follows the theme.
            Item {
                anchors {
                    left: parent.left
                    leftMargin: Math.round(15 * root.ui)
                    verticalCenter: parent.verticalCenter
                }
                width: Math.round(18 * root.ui)
                height: width

                Rectangle {
                    width: Math.round(13 * root.ui)
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: Math.max(2, Math.round(2 * root.ui))
                    border.color: theme.muted
                }

                Rectangle {
                    x: Math.round(10 * root.ui)
                    y: Math.round(12 * root.ui)
                    width: Math.round(8 * root.ui)
                    height: Math.max(2, Math.round(2 * root.ui))
                    radius: height / 2
                    color: theme.muted
                    rotation: 45
                    transformOrigin: Item.Left
                }
            }
        }

        ListView {
            id: results
            anchors {
                top: searchField.bottom
                bottom: parent.bottom
                left: searchField.left
                topMargin: Math.round(12 * root.ui)
                bottomMargin: Math.round(20 * root.ui)
            }
            width: searchField.width
            visible: dialog.searching
            clip: true
            model: dialog.searchResults
            spacing: Math.round(4 * root.ui)
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 0
            delegate: ItemDelegate {
                id: result
                required property var modelData
                required property int index
                readonly property bool lit: ListView.isCurrentItem
                width: results.width
                height: Math.round(58 * root.ui)
                padding: 0
                focusPolicy: Qt.NoFocus
                onClicked: dialog.goToSetting(modelData)

                background: Rectangle {
                    radius: root.corner
                    color: result.lit ? theme.foreground : result.hovered ? Qt.alpha(theme.foreground, 0.07) : "transparent"
                }

                contentItem: Column {
                    leftPadding: Math.round(18 * root.ui)
                    rightPadding: Math.round(12 * root.ui)
                    topPadding: Math.round(9 * root.ui)
                    spacing: Math.round(1 * root.ui)

                    Label {
                        width: parent.width - parent.leftPadding - parent.rightPadding
                        text: result.modelData.name
                        font.pixelSize: Math.round(16 * root.ui)
                        color: result.lit ? theme.background : theme.foreground
                        elide: Text.ElideRight
                    }

                    Label {
                        width: parent.width - parent.leftPadding - parent.rightPadding
                        text: result.modelData.sectionName
                        font.pixelSize: Math.round(13 * root.ui)
                        color: result.lit ? Qt.alpha(theme.background, 0.7) : theme.muted
                        elide: Text.ElideRight
                    }
                }
            }

            Label {
                anchors {
                    left: parent.left
                    right: parent.right
                    leftMargin: Math.round(18 * root.ui)
                }
                visible: results.count === 0
                text: qsTr("No setting matches.")
                color: theme.muted
                font.pixelSize: Math.round(15 * root.ui)
                wrapMode: Text.WordWrap
            }
        }

        ListView {
            id: sections
            anchors {
                top: searchField.bottom
                bottom: parent.bottom
                left: searchField.left
                topMargin: Math.round(12 * root.ui)
            }
            visible: !dialog.searching
            width: Math.round(300 * root.ui)
            model: bar.count
            currentIndex: bar.currentIndex
            spacing: Math.round(4 * root.ui)
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            // Up and down choose a section; right or the confirm button steps into it.
            Keys.onUpPressed: step(-1)
            Keys.onDownPressed: step(1)
            Keys.onRightPressed: enter()
            Keys.onReturnPressed: enter()
            function step(by) {
                const before = bar.currentIndex;
                if (by < 0)
                    bar.decrementCurrentIndex();
                else
                    bar.incrementCurrentIndex();
                if (bar.currentIndex !== before)
                    root.tick(0);
            }
            function enter() {
                dialog.focusCurrentTabFirstItem();
                root.tick(1);
            }
            delegate: C.SectionButton {
                required property int index
                width: sections.width
                text: bar.itemAt(index).text
                selected: bar.currentIndex === index
                listFocused: sections.activeFocus
                onClicked: {
                    bar.currentIndex = index;
                    sections.forceActiveFocus(Qt.TabFocusReason);
                }
            }
        }

        TabBar {
            id: bar
            visible: false
            TabButton {
                id: general
                text: qsTr("General")
                focusPolicy: Qt.NoFocus
            }

            TabButton {
                id: video
                text: qsTr("Video")
                focusPolicy: Qt.NoFocus
            }

            TabButton {
                id: stream
                text: qsTr("Stream")
                focusPolicy: Qt.NoFocus
            }

            TabButton {
                text: qsTr("Sound & Network")
                id: audio
                focusPolicy: Qt.NoFocus
            }

            TabButton {
                text: qsTr("Consoles")
                id: consoles
                focusPolicy: Qt.NoFocus
            }

            TabButton {
                text: qsTr("Keyboard")
                id: keys
                focusPolicy: Qt.NoFocus
            }

            TabButton {
                text: qsTr("Controllers")
                id: controllers
                focusPolicy: Qt.NoFocus
            }

            TabButton {
                text: qsTr("PlayStation Network")
                id: remote
                focusPolicy: Qt.NoFocus
            }

            TabButton {
                text: qsTr("Profiles & Logs")
                id: config
                focusPolicy: Qt.NoFocus
            }
        }

        // The section's name and what it covers.
        readonly property var blurbs: [
            qsTr("How sessions end, and what Farplay shows about you."),
            qsTr("How the stream is decoded and drawn on this computer."),
            qsTr("What the console sends: resolution, frame rate, bitrate and codec."),
            qsTr("Speakers, microphone, and how connection trouble is handled."),
            qsTr("The consoles paired with Farplay."),
            qsTr("Play with the keyboard: which key is which button."),
            qsTr("Button mapping, touchpad emulation and haptics."),
            qsTr("Your PSN sign-in, for registering without a code and playing away from home."),
            qsTr("Separate setups per person, backups, and troubleshooting.")
        ]

        Rectangle {
            id: panel
            anchors {
                top: parent.top
                bottom: parent.bottom
                left: sections.right
                right: parent.right
                topMargin: Math.round(24 * root.ui)
                bottomMargin: Math.round(20 * root.ui)
                leftMargin: Math.round(28 * root.ui)
                rightMargin: Math.round(Math.max(32 * root.ui, dialog.width * 0.04))
            }
            radius: root.corner
            color: Qt.alpha(theme.background, 0.55)
            border.color: theme.border
        }

        ColumnLayout {
            id: sectionHeading
            anchors {
                top: panel.top
                left: panel.left
                right: panel.right
                topMargin: Math.round(28 * root.ui)
                leftMargin: Math.round(40 * root.ui)
                rightMargin: Math.round(40 * root.ui)
            }
            spacing: Math.round(6 * root.ui)

            RowLayout {
                spacing: Math.round(16 * root.ui)

                Label {
                    Layout.fillWidth: true
                    text: bar.currentItem ? bar.currentItem.text : ""
                    font.pixelSize: Math.round(30 * root.ui)
                    font.bold: true
                    elide: Text.ElideRight
                }

                // Outside the D-pad's path: Options on a controller, Ctrl+R on a keyboard.
                C.ChoicePill {
                    id: resetSectionButton
                    quiet: true
                    focusPolicy: Qt.NoFocus
                    text: qsTr("Reset this section")
                    enabled: dialog.sectionResettable
                    help: qsTr("Puts this section's settings back to their defaults, after asking. Leaves alone what has no known default, and never touches consoles, sign-in, keys or profiles.")
                    onClicked: dialog.resetSection()
                }
            }

            Label {
                Layout.fillWidth: true
                text: parent.parent.blurbs[bar.currentIndex] || ""
                color: theme.muted
                font.pixelSize: Math.round(15 * root.ui)
                elide: Text.ElideRight
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: Math.round(14 * root.ui)
                implicitHeight: 1
                color: theme.border
            }
        }

        ParallelAnimation {
            id: sectionIn
            NumberAnimation { target: sectionStack; property: "opacity"; from: 0.0; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
            NumberAnimation { target: sectionShift; property: "y"; from: Math.round(16 * root.ui); to: 0; duration: 260; easing.type: Easing.OutCubic }
            NumberAnimation { target: sectionHeading; property: "opacity"; from: 0.3; to: 1.0; duration: 200 }
        }

        StackLayout {
            id: sectionStack
            transform: Translate { id: sectionShift }
            anchors {
                top: sectionHeading.bottom
                left: panel.left
                right: panel.right
                rightMargin: 2
                bottom: panel.bottom
                bottomMargin: 2
            }
            currentIndex: bar.currentIndex
            onCurrentIndexChanged: {
                sectionIn.restart();
                // While the list has the focus, browsing sections keeps it there.
                if (sections.activeFocus)
                    return;
                dialog.focusCurrentTabFirstItem()
                Qt.callLater(dialog.ensureActiveFocusVisible)
            }

            Item {
                // General
                Flickable {
                    id: generalFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, generalLayout.width)
                    contentHeight: generalLayout.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: generalFlick.contentHeight > generalFlick.height
                    }
                    ColumnLayout {
                        id: generalLayout
                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                        }
                        spacing: Math.round(12 * root.ui)
                        GridLayout {
                            Layout.alignment: Qt.AlignLeft
                            columns: 3
                            rowSpacing: Math.round(12 * root.ui)
                            columnSpacing: Math.round(16 * root.ui)

                            Label {
                                // Sets the width of the names' column, here and in the rows below.
                                Layout.minimumWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("When You Disconnect")
                            }

                        C.ComboBox {
                            help: qsTr("What happens to the console when you end a session: leave it on, put it in rest mode, or ask each time.")
                            id: disconnectAction
                            Layout.preferredWidth: Math.round(400 * root.ui)
                            firstInFocusChain: true
                            model: [qsTr("Leave Console On"), qsTr("Put Console in Rest Mode"), qsTr("Ask")]
                            currentIndex: Chiaki.settings.disconnectAction
                            onActivated: index => Chiaki.settings.disconnectAction = index
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: Ask")
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("When This Computer Sleeps")
                        }

                        C.ComboBox {
                            help: qsTr("What happens to the console when this computer goes to sleep during a session.")
                            Layout.preferredWidth: Math.round(400 * root.ui)
                            model: [qsTr("Leave Console On"), qsTr("Put Console in Rest Mode")]
                            currentIndex: Chiaki.settings.suspendAction
                            onActivated: index => Chiaki.settings.suspendAction = index
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: Leave Console On")
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Steam Deck Haptics")
                            visible: (typeof Chiaki.settings.steamDeckHaptics !== "undefined")
                        }

                        C.CheckBox {
                            help: qsTr("Plays the DualSense's detailed haptics through the Steam Deck's own motors. Feels better, sounds noisier.")
                            text: qsTr("Use the Steam Deck's motors for detailed haptics")
                            checked: {
                                if(typeof Chiaki.settings.steamDeckHaptics !== "undefined")
                                    Chiaki.settings.steamDeckHaptics
                                else
                                    false
                            }
                            onToggled: Chiaki.settings.steamDeckHaptics = checked
                            visible: (typeof Chiaki.settings.steamDeckHaptics !== "undefined")
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                            visible: (typeof Chiaki.settings.steamDeckHaptics !== "undefined")
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Steam Deck Vertical")
                            visible: typeof Chiaki.settings.verticalDeck !== "undefined"
                        }

                        C.CheckBox {
                            help: qsTr("Reads motion controls correctly while the Steam Deck is held upright.")
                            text: qsTr("Hold the Steam Deck upright")
                            checked: {
                                if(typeof Chiaki.settings.verticalDeck !== "undefined")
                                    Chiaki.settings.verticalDeck
                                else
                                    false
                            }
                            onToggled: Chiaki.settings.verticalDeck = checked
                            visible: typeof Chiaki.settings.verticalDeck !== "undefined"
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                            visible: typeof Chiaki.settings.verticalDeck !== "undefined"
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Sound and Picture")
                        }

                        C.ComboBox {
                            help: qsTr("Turn off sound, picture, or both for a session, for example to use only the controller or only the audio.")
                            Layout.preferredWidth: Math.round(400 * root.ui)
                            model: [qsTr("Audio and Video Enabled"), qsTr("Audio Disabled"), qsTr("Video Disabled"), qsTr("Audio and Video Disabled")]
                            currentIndex: Chiaki.settings.audioVideoDisabled
                            onActivated: index => Chiaki.settings.audioVideoDisabled = index
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: Audio and Video Enabled")
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Log Folder")
                        }

                        Label {
                            Layout.maximumWidth: Math.round(600 * root.ui)
                            text: Chiaki.settings.logDirectory
                            verticalAlignment: Text.AlignVCenter
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: 10

                            C.Button {
                                help: qsTr("Opens the folder with Farplay's log files, which help when something goes wrong.")
                                id: openButton
                                anchors {
                                    left: parent.left
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: parent.paintedWidth + 20
                                }
                                text: qsTr("Open")
                                onClicked: Qt.openUrlExternally("file://" + parent.text);
                                Material.roundedScale: root.corner
                            }
                        }
                        Label {

                        }
                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Navigation Feedback")
                        }
                        C.CheckBox {
                            help: qsTr("A soft tick, and a pulse on the controller, when you move through the menus.")
                            id: navFeedback
                            // On unless the setting says otherwise.
                            checked: Chiaki.settings.navFeedbackEnabled !== false
                            onToggled: Chiaki.settings.navFeedbackEnabled = checked
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: on")
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Streamer Mode")
                        }
                        C.CheckBox {
                            help: qsTr("Hides addresses, console IDs and account details everywhere in the app, for when you share your screen.")
                            id: streamerMode
                            checked: Chiaki.settings.streamerMode
                            onToggled: Chiaki.settings.streamerMode = !Chiaki.settings.streamerMode
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Stream Menu Shortcut")
                        }
                        C.CheckBox {
                            help: qsTr("Lets a button combination on the controller open the stream menu during play. With a keyboard it is always Ctrl+O.")
                            id: streamMenu
                            checked: Chiaki.settings.streamMenuEnabled
                            onToggled: Chiaki.settings.streamMenuEnabled = !Chiaki.settings.streamMenuEnabled
                            KeyNavigation.priority: KeyNavigation.BeforeItem
                            KeyNavigation.up: streamerMode
                            KeyNavigation.down: {
                                if(streamMenuShortcut1.visible)
                                    streamMenuShortcut1
                                else
                                    streamMenu
                            }
                        }

                            C.DefaultLabel {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Default: on")
                            }
                        }
                        RowLayout {
                            spacing: Math.round(16 * root.ui)
                            visible: Chiaki.settings.streamMenuEnabled
                            Layout.alignment: Qt.AlignLeft
                            Label {
                                Layout.preferredWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Stream Menu Buttons")
                            }

                        C.ComboBox {
                            help: qsTr("The buttons to press together to open the stream menu. Use up to four; leave the rest on Not Used.")
                            id: streamMenuShortcut1
                            Layout.preferredWidth: Math.round(148 * root.ui)
                            implicitContentWidthPolicy: ComboBox.WidestText
                            firstInFocusChain: false
                            model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Circle"), qsTr("Square"), qsTr("Triangle"), qsTr("D-pad Left"), qsTr("D-pad Right"), qsTr("D-pad Up"), qsTr("D-pad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                            currentIndex: Chiaki.settings.streamMenuShortcut1
                            onActivated: index => Chiaki.settings.streamMenuShortcut1 = index
                            KeyNavigation.priority: {
                                if(!popup.visible)
                                    KeyNavigation.BeforeItem
                                else
                                    KeyNavigation.AfterItem
                            }
                            KeyNavigation.up: streamMenu
                            KeyNavigation.down: streamMenuShortcut1
                            KeyNavigation.right: streamMenuShortcut2
                        }

                        C.ComboBox {
                            help: qsTr("The buttons to press together to open the stream menu. Use up to four; leave the rest on Not Used.")
                            id: streamMenuShortcut2
                            Layout.preferredWidth: Math.round(148 * root.ui)
                            implicitContentWidthPolicy: ComboBox.WidestText
                            firstInFocusChain: false
                            model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Circle"), qsTr("Square"), qsTr("Triangle"), qsTr("D-pad Left"), qsTr("D-pad Right"), qsTr("D-pad Up"), qsTr("D-pad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                            currentIndex: Chiaki.settings.streamMenuShortcut2
                            onActivated: index => Chiaki.settings.streamMenuShortcut2 = index
                            KeyNavigation.priority: {
                                if(!popup.visible)
                                    KeyNavigation.BeforeItem
                                else
                                    KeyNavigation.AfterItem
                            }
                            KeyNavigation.up: streamMenu
                            KeyNavigation.down: streamMenuShortcut2
                            KeyNavigation.left: streamMenuShortcut1
                            KeyNavigation.right: streamMenuShortcut3
                        }

                        C.ComboBox {
                            help: qsTr("The buttons to press together to open the stream menu. Use up to four; leave the rest on Not Used.")
                            id: streamMenuShortcut3
                            Layout.preferredWidth: Math.round(148 * root.ui)
                            implicitContentWidthPolicy: ComboBox.WidestText
                            firstInFocusChain: false
                            model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Circle"), qsTr("Square"), qsTr("Triangle"), qsTr("D-pad Left"), qsTr("D-pad Right"), qsTr("D-pad Up"), qsTr("D-pad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                            currentIndex: Chiaki.settings.streamMenuShortcut3
                            onActivated: index => Chiaki.settings.streamMenuShortcut3 = index
                            KeyNavigation.priority: {
                                if(!popup.visible)
                                    KeyNavigation.BeforeItem
                                else
                                    KeyNavigation.AfterItem
                            }
                            KeyNavigation.up: streamMenu
                            KeyNavigation.down: streamMenuShortcut3
                            KeyNavigation.left: streamMenuShortcut2
                            KeyNavigation.right: streamMenuShortcut4
                        }

                        C.ComboBox {
                            help: qsTr("The buttons to press together to open the stream menu. Use up to four; leave the rest on Not Used.")
                            id: streamMenuShortcut4
                            Layout.preferredWidth: Math.round(148 * root.ui)
                            implicitContentWidthPolicy: ComboBox.WidestText
                            firstInFocusChain: false
                            model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Circle"), qsTr("Square"), qsTr("Triangle"), qsTr("D-pad Left"), qsTr("D-pad Right"), qsTr("D-pad Up"), qsTr("D-pad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                            currentIndex: Chiaki.settings.streamMenuShortcut4
                            onActivated: index => Chiaki.settings.streamMenuShortcut4 = index
                            KeyNavigation.priority: {
                                if(!popup.visible)
                                    KeyNavigation.BeforeItem
                                else
                                    KeyNavigation.AfterItem
                            }
                            KeyNavigation.up: streamMenu
                            KeyNavigation.down: streamMenuShortcut4
                            KeyNavigation.left: streamMenuShortcut3
                            KeyNavigation.right: streamMenuShortcut4
                        }

                            C.DefaultLabel {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Default: L1 + R1 + L3 + R3")
                                controls: [streamMenuShortcut1, streamMenuShortcut2, streamMenuShortcut3, streamMenuShortcut4]
                            }
                        }
                    }
                }
            }

            Item {
                // Video
                Flickable {
                    id: videoFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, videoGrid.width)
                    contentHeight: videoGrid.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: videoFlick.contentHeight > videoFlick.height
                    }
                    GridLayout {
                        id: videoGrid
                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                        }
                        columns: 3
                        rowSpacing: 10
                        columnSpacing: 20

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Hardware Decoder")
                        }

                    RowLayout {
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        spacing: 12

                        C.ComboBox {
                            help: qsTr("Decodes video on the graphics card. Auto picks the best one found; choose none to decode on the processor.")
                            id: hwDecoderCombo
                            Layout.preferredWidth: Math.round(220 * root.ui)
                            model: Chiaki.settings.availableDecoders
                            currentIndex: Math.max(0, model.indexOf(Chiaki.settings.decoder))
                            KeyNavigation.priority: KeyNavigation.BeforeItem
                            KeyNavigation.up: hwDecoderCombo
                            KeyNavigation.right: zeroCopyCheck
                            KeyNavigation.down: windowTypeCombo
                            onActivated: (index) => Chiaki.settings.decoder = index ? model[index] : ""
                        }

                        Label {
                            text: qsTr("Zero-Copy")
                        }

                        C.CheckBox {
                            help: qsTr("Hands decoded frames to the renderer without copying them. Faster, but turn it off if the picture is garbled.")
                            id: zeroCopyCheck
                            KeyNavigation.priority: KeyNavigation.BeforeItem
                            KeyNavigation.up: zeroCopyCheck
                            KeyNavigation.left: hwDecoderCombo
                            KeyNavigation.down: windowTypeCombo
                            checked: Chiaki.settings.useZeroCopy
                            onToggled: Chiaki.settings.useZeroCopy = checked
                        }
                    }

                    C.DefaultLabel {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: Auto")
                        control: hwDecoderCombo
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Window Type")
                    }

                    C.ComboBox {
                        help: qsTr("How the stream fills the window: its own resolution, a custom one, fullscreen, zoomed to hide black bars, or stretched.")
                        id: windowTypeCombo
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        popup.width: Math.round(500 * root.ui)
                        model: [qsTr("Stream Resolution"), qsTr("Custom Resolution"), qsTr("Resizable Window"), qsTr("Fullscreen"), qsTr("Zoom (set in the stream menu)"), qsTr("Stretch")]
                        currentIndex: Chiaki.settings.windowType
                        onActivated: (index) => Chiaki.settings.windowType = index;
                    }

                    C.DefaultLabel {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: Fullscreen")
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Custom Resolution Width")
                        visible: Chiaki.settings.windowType == 1
                    }

                    C.TextField {
                        help: qsTr("Window width in pixels when Window Type is Custom Resolution.")
                        id: customResolutionWidth
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        visible: Chiaki.settings.windowType == 1
                        text: Chiaki.settings.customResolutionWidth
                        Material.accent: text && !validate() ? Material.Red : undefined
                        onEditingFinished: {
                            if (validate()) {
                                Chiaki.settings.customResolutionWidth = parseInt(text);
                            } else {
                                Chiaki.settings.customResolutionWidth = 0;
                                text = "";
                            }
                        }
                        function validate() {
                            var num = parseInt(text);
                            return num >= 0 && num <= 9999;
                        }
                    }

                    C.DefaultLabel {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: 1920")
                        visible: Chiaki.settings.windowType == 1
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Custom Resolution Height")
                        visible: Chiaki.settings.windowType == 1
                    }

                    C.TextField {
                        help: qsTr("Window height in pixels when Window Type is Custom Resolution.")
                        id: customResolutionHeight
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        visible: Chiaki.settings.windowType == 1
                        text: Chiaki.settings.customResolutionHeight
                        Material.accent: text && !validate() ? Material.Red : undefined
                        onEditingFinished: {
                            if (validate()) {
                                Chiaki.settings.customResolutionHeight = parseInt(text);
                            } else {
                                Chiaki.settings.customResolutionHeight = 0;
                                text = "";
                            }
                        }
                        function validate() {
                            var num = parseInt(text);
                            return num >= 0 && num <= 9999;
                        }
                    }

                    C.DefaultLabel {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: 1080")
                        visible: Chiaki.settings.windowType == 1
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Double-click for Fullscreen")
                    }

                    C.CheckBox {
                        help: qsTr("Double-click the stream to enter or leave fullscreen.")
                        checked: Chiaki.settings.fullscreenDoubleClick
                        onToggled: Chiaki.settings.fullscreenDoubleClick = checked
                    }

                    C.DefaultLabel {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: off")
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Hide Pointer While Playing")
                    }
                    C.CheckBox {
                        help: qsTr("Hides the mouse pointer over the stream once it stops moving.")
                        checked: Chiaki.settings.hideCursor
                        onToggled: Chiaki.settings.hideCursor = !Chiaki.settings.hideCursor
                    }

                    C.DefaultLabel {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: on")
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Vertical Sync")
                    }

                    C.CheckBox {
                        help: qsTr("Waits for the display before showing a frame. Removes tearing, at the cost of a little input delay.")
                        checked: Chiaki.settings.vSyncEnabled
                        onClicked: {
                            Chiaki.settings.vSyncEnabled = checked
                            if (Chiaki.window.runtimeRendererBackend === 1 && Chiaki.settings.restartApplication())
                                Qt.quit()
                        }
                    }

                    C.DefaultLabel {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: off")
                        restarts: Chiaki.window.runtimeRendererBackend === 1
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Render Preset")
                    }

                    C.ComboBox {
                        help: qsTr("Picture quality of the renderer. Higher presets sharpen and upscale more and need more graphics power.")
                        Layout.preferredWidth: Math.round(520 * root.ui)
                        model: [qsTr("Fast"), qsTr("Default"), qsTr("High Quality"), qsTr("High Quality + Spatial Upscaling"), qsTr("High Quality + Advanced Spatial Upscaling"), qsTr("Custom")]
                        currentIndex: Chiaki.settings.videoPreset
                        onActivated: (index) => {
                            Chiaki.settings.videoPreset = index;
                            switch (index) {
                            case 0: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Fast; break;
                            case 1: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Default; break;
                            case 2: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQuality; break;
                            case 3: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQualitySpatial; break;
                            case 4: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQualityAdvancedSpatial; break;
                            case 5: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Custom; break;
                            }
                        }
                    }

                    C.DefaultLabel {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: High Quality")
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Frame Delivery")
                    }

                    C.ComboBox {
                        help: qsTr("Direct Mapping shows every frame as soon as it is decoded, for the lowest delay. Frame Queue paces frames evenly and allows the frame mixer.")
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("Direct Mapping"), qsTr("Frame Queue")]
                        currentIndex: Chiaki.settings.directFrameMapping ? 0 : 1
                        onActivated: (index) => {
                            const direct = index === 0;
                            if (direct === Chiaki.settings.directFrameMapping)
                                return;
                            Chiaki.settings.directFrameMapping = direct;
                            if (Chiaki.settings.restartApplication())
                                Qt.quit();
                        }
                    }

                    C.DefaultLabel {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: Direct Mapping")
                        restarts: true
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Frame Mixer")
                    }

                    C.ComboBox {
                        help: qsTr("Blends frames when the stream and the display run at different rates. Only used with Frame Queue.")
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("None"), qsTr("Oversample"), qsTr("Hermite"), qsTr("Linear"), qsTr("Cubic")]
                        enabled: !Chiaki.settings.directFrameMapping
                        currentIndex: Chiaki.settings.directFrameMapping ? 0 : Chiaki.settings.placeboFrameMixer
                        onActivated: index => Chiaki.settings.placeboFrameMixer = index
                    }

                    C.DefaultLabel {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: None")
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Renderer Backend")
                    }

                    C.ComboBox {
                        help: qsTr("The graphics API used to draw. Vulkan is faster and supports HDR; OpenGL is the fallback for older hardware. Applies after a restart.")
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("Vulkan"), qsTr("OpenGL")]
                        currentIndex: Chiaki.settings.rendererBackend
                        onActivated: (index) => {
                            if (index === Chiaki.settings.rendererBackend)
                                return;
                            Chiaki.settings.rendererBackend = index;
                            if (Chiaki.settings.restartApplication())
                                Qt.quit();
                        }
                    }

                    C.DefaultLabel {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: Vulkan")
                        restarts: true
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Vulkan Deferred Swap")
                        visible: Chiaki.settings.rendererBackend == 0
                    }

                    C.CheckBox {
                        help: qsTr("Presents frames from a separate thread so a slow display never holds up decoding. Try it if the stream stutters.")
                        checked: Chiaki.settings.vulkanDeferredSwap
                        onToggled: Chiaki.settings.vulkanDeferredSwap = checked
                        visible: Chiaki.settings.rendererBackend == 0
                    }

                    C.DefaultLabel {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: off")
                        visible: Chiaki.settings.rendererBackend == 0
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Renderer Fine-tuning")
                        visible: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom
                    }

                    C.Button {
                        help: qsTr("Fine-tune scaling, debanding, dithering and tone mapping. Used when Render Preset is Custom.")
                        id: customRendererSettings
                        text: qsTr("Open")
                        onClicked: root.showPlaceboSettingsDialog()
                        Material.roundedScale: root.corner
                        visible: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom
                    }

                    Label { visible: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Display Settings")
                    }

                    C.Button {
                        help: qsTr("Tell the renderer what your display can show: color space, transfer curve, peak brightness and contrast.")
                        id: displaySettings
                        text: qsTr("Open")
                        onClicked: root.showDisplaySettingsDialog()
                        Material.roundedScale: root.corner
                        lastInFocusChain: true
                    }

                    Label {}
                    }
                }
            }

            Item {
                // Stream
                Flickable {
                    id: streamFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, streamLayout.width)
                    contentHeight: streamLayout.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: streamFlick.contentHeight > streamFlick.height
                    }
                    ColumnLayout {
                        id: streamLayout
                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                        }
                        spacing: Math.round(14 * root.ui)

                        // One choice that sets everything below, and the renderer with it.
                        RowLayout {
                            id: qualityRow
                            Layout.topMargin: Math.round(4 * root.ui)
                            spacing: Math.round(12 * root.ui)
                            readonly property var pills: [qualityBest, qualityBalanced, qualityLowest]
                            function move(from, by) {
                                const to = from + by;
                                if (to < 0 || to >= pills.length)
                                    return false;
                                pills[to].forceActiveFocus(Qt.TabFocusReason);
                                return true;
                            }

                            Label {
                                Layout.preferredWidth: dialog.labelColumn + Math.round(8 * root.ui)
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Quality")
                            }

                            C.ChoicePill {
                                id: qualityBest
                                text: qsTr("Best picture")
                                searchName: qsTr("Quality: Best picture")
                                help: dialog.qualityHelp(0)
                                selected: dialog.currentQuality === 0
                                onClicked: dialog.applyQuality(0)
                                Keys.onPressed: (event) => qualityRow.keys(0, event)
                            }

                            C.ChoicePill {
                                id: qualityBalanced
                                text: qsTr("Balanced")
                                searchName: qsTr("Quality: Balanced")
                                help: dialog.qualityHelp(1)
                                selected: dialog.currentQuality === 1
                                onClicked: dialog.applyQuality(1)
                                Keys.onPressed: (event) => qualityRow.keys(1, event)
                            }

                            C.ChoicePill {
                                id: qualityLowest
                                text: qsTr("Lowest delay")
                                searchName: qsTr("Quality: Lowest delay")
                                help: dialog.qualityHelp(2)
                                selected: dialog.currentQuality === 2
                                onClicked: dialog.applyQuality(2)
                                Keys.onPressed: (event) => qualityRow.keys(2, event)
                            }

                            Label {
                                Layout.leftMargin: Math.round(6 * root.ui)
                                visible: dialog.currentQuality < 0
                                text: qsTr("Custom")
                                color: theme.muted
                                font.pixelSize: Math.round(15 * root.ui)
                            }

                            // Left and right walk the choices, down goes on to
                            // the detailed settings, and left off the first one
                            // is the way back to the sections.
                            function keys(index, event) {
                                switch (event.key) {
                                case Qt.Key_Left:
                                    event.accepted = move(index, -1);
                                    break;
                                case Qt.Key_Right:
                                    move(index, 1);
                                    event.accepted = true;
                                    break;
                                case Qt.Key_Down:
                                    consoleSelection.forceActiveFocus(Qt.TabFocusReason);
                                    event.accepted = true;
                                    break;
                                case Qt.Key_Up:
                                    event.accepted = true;
                                    break;
                                case Qt.Key_Return:
                                case Qt.Key_Enter:
                                    pills[index].clicked();
                                    event.accepted = true;
                                    break;
                                }
                            }
                        }

                        Label {
                            Layout.topMargin: Math.round(10 * root.ui)
                            text: qsTr("Fine-tune")
                            color: theme.muted
                            font.pixelSize: Math.round(15 * root.ui)
                        }

                    GridLayout {
                        id: streamGrid
                        columns: 3
                        rowSpacing: 10
                        columnSpacing: 20

                        Label {
                            Layout.minimumWidth: dialog.labelColumn
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Settings For")
                        }


                    C.ComboBox {
                        help: qsTr("PS4 and PS5 keep separate stream settings. Choose which console's settings to edit.")
                        id: consoleSelection
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        Layout.alignment: Qt.AlignLeft
                        model: [qsTr("PS4"), qsTr("PS5")]
                        currentIndex: selectedConsole
                        onActivated: (index) => selectedConsole = index
                        KeyNavigation.up: dialog.currentQuality === 2 ? qualityLowest : dialog.currentQuality === 1 ? qualityBalanced : qualityBest
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                        KeyNavigation.down: {
                            if(selectedConsole == SettingsDialog.Console.PS4)
                                resolutionLocalPS4
                            else
                                resolutionLocalPS5

                        }

                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("")
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("")
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("")
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("")
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("")
                    }

                    Label {
                        Layout.alignment: Qt.AlignCenter
                        text: qsTr("Local")
                    }

                    Label {
                        Layout.alignment: Qt.AlignCenter
                        text: qsTr("Remote")
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Resolution")
                    }

                    C.ComboBox {
                        help: qsTr("Picture size of the stream. Local is used on your home network, Remote over the internet. 1080p needs a PS5 or PS4 Pro.")
                        id: resolutionLocalPS4
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("360p"), qsTr("540p"), qsTr("720p (Default)"), qsTr("1080p (PS5 and PS4 Pro)")]
                        currentIndex: Chiaki.settings.resolutionLocalPS4 - 1
                        onActivated: (index) => {
                            Chiaki.settings.resolutionLocalPS4 = index + 1
                            Chiaki.settings.bitrateLocalPS4 = 0
                        }
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        KeyNavigation.right: resolutionRemotePS4
                        KeyNavigation.down: fpsLocalPS4
                        KeyNavigation.up: consoleSelection
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        help: qsTr("Picture size of the stream. Local is used on your home network, Remote over the internet. 1080p needs a PS5 or PS4 Pro.")
                        id: resolutionRemotePS4
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("360p"), qsTr("540p"), qsTr("720p (Default)"), qsTr("1080p (PS5 and PS4 Pro)")]
                        currentIndex: Chiaki.settings.resolutionRemotePS4 - 1
                        onActivated: (index) => {
                            Chiaki.settings.resolutionRemotePS4 = index + 1
                            Chiaki.settings.bitrateRemotePS4 = 0
                        }
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        KeyNavigation.left: resolutionLocalPS4
                        KeyNavigation.down: fpsRemotePS4
                        KeyNavigation.up: consoleSelection
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        help: qsTr("Picture size of the stream. Local is used on your home network, Remote over the internet. 1080p needs a PS5 or PS4 Pro.")
                        id: resolutionLocalPS5
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("360p"), qsTr("540p"), qsTr("720p"), qsTr("1080p (Default)")]
                        currentIndex: Chiaki.settings.resolutionLocalPS5 - 1
                        onActivated: (index) => {
                            Chiaki.settings.resolutionLocalPS5 = index + 1
                            Chiaki.settings.bitrateLocalPS5 = 0
                        }
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        KeyNavigation.right: resolutionRemotePS5
                        KeyNavigation.up: consoleSelection
                        KeyNavigation.down: fpsLocalPS5
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        help: qsTr("Picture size of the stream. Local is used on your home network, Remote over the internet. 1080p needs a PS5 or PS4 Pro.")
                        id: resolutionRemotePS5
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("360p"), qsTr("540p"), qsTr("720p (Default)"), qsTr("1080p")]
                        currentIndex: Chiaki.settings.resolutionRemotePS5 - 1
                        onActivated: (index) => {
                            Chiaki.settings.resolutionRemotePS5 = index + 1
                            Chiaki.settings.bitrateRemotePS5 = 0
                        }
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        KeyNavigation.left: resolutionLocalPS5
                        KeyNavigation.up: consoleSelection
                        KeyNavigation.down: fpsRemotePS5
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("FPS")
                    }

                    C.ComboBox {
                        help: qsTr("Frames per second of the stream. 60 is smoother; 30 needs half the bandwidth.")
                        id: fpsLocalPS4
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("30 fps"), qsTr("60 fps (Default)")]
                        currentIndex: (Chiaki.settings.fpsLocalPS4 / 30) - 1
                        onActivated: (index) => Chiaki.settings.fpsLocalPS4 = (index + 1) * 30
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        KeyNavigation.up: resolutionLocalPS4
                        KeyNavigation.right: fpsRemotePS4
                        KeyNavigation.down: bitrateLocalPS4
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        help: qsTr("Frames per second of the stream. 60 is smoother; 30 needs half the bandwidth.")
                        id: fpsRemotePS4
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("30 fps"), qsTr("60 fps (Default)")]
                        currentIndex: (Chiaki.settings.fpsRemotePS4 / 30) - 1
                        onActivated: (index) => Chiaki.settings.fpsRemotePS4 = (index + 1) * 30
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        KeyNavigation.up: resolutionRemotePS4
                        KeyNavigation.left: fpsLocalPS4
                        KeyNavigation.down: bitrateRemotePS4
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        help: qsTr("Frames per second of the stream. 60 is smoother; 30 needs half the bandwidth.")
                        id: fpsLocalPS5
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("30 fps"), qsTr("60 fps (Default)")]
                        currentIndex: (Chiaki.settings.fpsLocalPS5 / 30) - 1
                        onActivated: (index) => Chiaki.settings.fpsLocalPS5 = (index + 1) * 30
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        KeyNavigation.up: resolutionLocalPS5
                        KeyNavigation.right: fpsRemotePS5
                        KeyNavigation.down: bitrateLocalPS5
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        help: qsTr("Frames per second of the stream. 60 is smoother; 30 needs half the bandwidth.")
                        id: fpsRemotePS5
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("30 fps"), qsTr("60 fps (Default)")]
                        currentIndex: (Chiaki.settings.fpsRemotePS5 / 30) - 1
                        onActivated: (index) => Chiaki.settings.fpsRemotePS5 = (index + 1) * 30
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        KeyNavigation.up: resolutionRemotePS5
                        KeyNavigation.left: fpsLocalPS5
                        KeyNavigation.down: bitrateRemotePS5
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Bitrate")
                    }

                    C.Slider {
                        help: qsTr("Data used per second of video. Higher looks cleaner but needs a faster, steadier connection. Lower it if the picture breaks up.")
                        id: bitrateLocalPS4
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        property var bitrate: {
                            var rate = 0;
                            switch (Chiaki.settings.resolutionLocalPS4) {
                            case 1: rate = 2; break; // 360p
                            case 2: rate = 6; break; // 540p
                            case 3: rate = 10; break; // 720p
                            case 4: rate = 15; break; // 1080p
                            }
                            return rate;
                        }
                        Layout.preferredWidth: Math.round(200 * root.ui)
                        from: 2
                        to: 100
                        stepSize: 1
                        value: Chiaki.settings.bitrateLocalPS4 / 1000 ? (Chiaki.settings.bitrateLocalPS4 / 1000) : bitrate
                        onMoved: Chiaki.settings.bitrateLocalPS4 = value * 1000;
                        KeyNavigation.up: fpsLocalPS4
                        KeyNavigation.down: bitrateLocalPS4
                        KeyNavigation.priority: KeyNavigation.BeforeItem
                        Label {
                            anchors {
                                left: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: 10
                            }
                            textFormat: Text.StyledText
                            text: qsTr("%1 Mbps").arg(parent.value) + " <font color=\"" + theme.muted + "\">" + qsTr("· default %1").arg(parent.bitrate.toFixed(0)) + "</font>"
                        }
                    }

                    C.Slider {
                        help: qsTr("Data used per second of video. Higher looks cleaner but needs a faster, steadier connection. Lower it if the picture breaks up.")
                        id: bitrateRemotePS4
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        property var bitrate: {
                            var rate = 0;
                            switch (Chiaki.settings.resolutionRemotePS4) {
                            case 1: rate = 2; break; // 360p
                            case 2: rate = 6; break; // 540p
                            case 3: rate = 10; break; // 720p
                            case 4: rate = 15; break; // 1080p
                            }
                            return rate;
                        }
                        Layout.preferredWidth: Math.round(200 * root.ui)
                        from: 2
                        to: 100
                        stepSize: 1
                        value: Chiaki.settings.bitrateRemotePS4 / 1000 ? (Chiaki.settings.bitrateRemotePS4 / 1000) : bitrate
                        onMoved: Chiaki.settings.bitrateRemotePS4 = value * 1000;
                        KeyNavigation.up: fpsRemotePS4
                        KeyNavigation.down: bitrateRemotePS4
                        KeyNavigation.priority: KeyNavigation.BeforeItem
                        lastInFocusChain: true

                        Label {
                            anchors {
                                left: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: 10
                            }
                            textFormat: Text.StyledText
                            text: qsTr("%1 Mbps").arg(parent.value) + " <font color=\"" + theme.muted + "\">" + qsTr("· default %1").arg(parent.bitrate.toFixed(0)) + "</font>"
                        }
                    }

                    C.Slider {
                        help: qsTr("Data used per second of video. Higher looks cleaner but needs a faster, steadier connection. Lower it if the picture breaks up.")
                        id: bitrateLocalPS5
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        property var bitrate: {
                            var rate = 0;
                            switch (Chiaki.settings.resolutionLocalPS5) {
                            case 1: rate = 2; break; // 360p
                            case 2: rate = 6; break; // 540p
                            case 3: rate = 10; break; // 720p
                            case 4: rate = 15; break; // 1080p
                            }
                            return rate;
                        }
                        Layout.preferredWidth: Math.round(200 * root.ui)
                        from: 2
                        to: 100
                        stepSize: 1
                        value: Chiaki.settings.bitrateLocalPS5 / 1000 ? (Chiaki.settings.bitrateLocalPS5 / 1000) : bitrate
                        onMoved: Chiaki.settings.bitrateLocalPS5 = value * 1000;
                        KeyNavigation.up: fpsLocalPS5
                        KeyNavigation.down: codecLocalPS5
                        KeyNavigation.priority: KeyNavigation.BeforeItem

                        Label {
                            anchors {
                                left: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: 10
                            }
                            textFormat: Text.StyledText
                            text: qsTr("%1 Mbps").arg(parent.value) + " <font color=\"" + theme.muted + "\">" + qsTr("· default %1").arg(parent.bitrate.toFixed(0)) + "</font>"
                        }
                    }

                    C.Slider {
                        help: qsTr("Data used per second of video. Higher looks cleaner but needs a faster, steadier connection. Lower it if the picture breaks up.")
                        id: bitrateRemotePS5
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        property var bitrate: {
                            var rate = 0;
                            switch (Chiaki.settings.resolutionRemotePS5) {
                            case 1: rate = 2; break; // 360p
                            case 2: rate = 6; break; // 540p
                            case 3: rate = 10; break; // 720p
                            case 4: rate = 15; break; // 1080p
                            }
                            return rate;
                        }
                        Layout.preferredWidth: Math.round(200 * root.ui)
                        from: 2
                        to: 100
                        stepSize: 1
                        value: Chiaki.settings.bitrateRemotePS5 / 1000 ? (Chiaki.settings.bitrateRemotePS5 / 1000) : bitrate
                        onMoved: Chiaki.settings.bitrateRemotePS5 = value * 1000;
                        KeyNavigation.up: fpsRemotePS5
                        KeyNavigation.down: codecRemotePS5
                        KeyNavigation.priority: KeyNavigation.BeforeItem
                        lastInFocusChain: true

                        Label {
                            anchors {
                                left: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: 10
                            }
                            textFormat: Text.StyledText
                            text: qsTr("%1 Mbps").arg(parent.value) + " <font color=\"" + theme.muted + "\">" + qsTr("· default %1").arg(parent.bitrate.toFixed(0)) + "</font>"
                        }
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Codec")
                        visible: selectedConsole == SettingsDialog.Console.PS5
                    }

                    C.ComboBox {
                        help: qsTr("How the video is compressed. H265 looks better at the same bitrate and H265 HDR adds high dynamic range; both are PS5 only.")
                        id: codecLocalPS5
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        property bool openGlBackend: Chiaki.settings.rendererBackend === 1
						model: openGlBackend ? [qsTr("H264"), qsTr("H265 (Default)")] : [qsTr("H264"), qsTr("H265 (Default)"), qsTr("H265 HDR")]
                        currentIndex: Chiaki.settings.codecLocalPS5
                        onActivated: (index) => Chiaki.settings.codecLocalPS5 = index
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        Keys.onReturnPressed: {
                            if (popup.visible) {
                                activated(highlightedIndex);
                                popup.close();
                            } else
                                popup.open();
                        }
                        KeyNavigation.up: bitrateLocalPS5
                        KeyNavigation.right: codecRemotePS5
                        KeyNavigation.down: codecLocalPS5
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                        C.ComboBox {
                            help: qsTr("How the video is compressed. H265 looks better at the same bitrate and H265 HDR adds high dynamic range; both are PS5 only.")
                            id: codecRemotePS5
                            Layout.preferredWidth: Math.round(400 * root.ui)
                        property bool openGlBackend: Chiaki.settings.rendererBackend === 1
                        model: openGlBackend ? [qsTr("H264"), qsTr("H265 (Default)")] : [qsTr("H264"), qsTr("H265 (Default)"), qsTr("H265 HDR")]
                            currentIndex: Chiaki.settings.codecRemotePS5
                            onActivated: (index) => Chiaki.settings.codecRemotePS5 = index
                            visible: selectedConsole == SettingsDialog.Console.PS5
                            lastInFocusChain: true
                            Keys.onReturnPressed: {
                                if (popup.visible) {
                                    activated(highlightedIndex);
                                    popup.close();
                                } else
                                    popup.open();
                            }
                            KeyNavigation.up: bitrateRemotePS5
                            KeyNavigation.left: codecLocalPS5
                            KeyNavigation.priority: {
                                if(!popup.visible)
                                    KeyNavigation.BeforeItem
                                else
                                    KeyNavigation.AfterItem
                            }
                        }

                        // What "Reset this section" goes by here. The rows show
                        // their defaults themselves, so these stay out of sight
                        // (and out of the layout).
                        C.DefaultLabel { visible: false; control: resolutionLocalPS4; text: "Default: 720p" }
                        C.DefaultLabel { visible: false; control: resolutionRemotePS4; text: "Default: 720p" }
                        C.DefaultLabel { visible: false; control: resolutionLocalPS5; text: "Default: 1080p" }
                        C.DefaultLabel { visible: false; control: resolutionRemotePS5; text: "Default: 720p" }
                        C.DefaultLabel { visible: false; control: fpsLocalPS4; text: "Default: 60 fps" }
                        C.DefaultLabel { visible: false; control: fpsRemotePS4; text: "Default: 60 fps" }
                        C.DefaultLabel { visible: false; control: fpsLocalPS5; text: "Default: 60 fps" }
                        C.DefaultLabel { visible: false; control: fpsRemotePS5; text: "Default: 60 fps" }
                        C.DefaultLabel { visible: false; control: bitrateLocalPS4; defaultValue: bitrateLocalPS4.bitrate }
                        C.DefaultLabel { visible: false; control: bitrateRemotePS4; defaultValue: bitrateRemotePS4.bitrate }
                        C.DefaultLabel { visible: false; control: bitrateLocalPS5; defaultValue: bitrateLocalPS5.bitrate }
                        C.DefaultLabel { visible: false; control: bitrateRemotePS5; defaultValue: bitrateRemotePS5.bitrate }
                        C.DefaultLabel { visible: false; control: codecLocalPS5; text: "Default: H265" }
                        C.DefaultLabel { visible: false; control: codecRemotePS5; text: "Default: H265" }
                    }
                    }
                }
            }

            Item {
                // Audio and Wifi
                Flickable {
                    id: audiowifiFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, audiowifigrid.width)
                    contentHeight: audiowifigrid.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        id: audiowifiScrollbar
                        policy: ScrollBar.AlwaysOn
                        visible: audiowifiFlick.contentHeight > audiowifiFlick.height
                    }
                    GridLayout {
                        id: audiowifigrid
                        columns: 3
                        rowSpacing: 10
                        columnSpacing: 20
                        onVisibleChanged: if (visible) Chiaki.settings.refreshAudioDevices()

                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                        }
                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Output Device")
                        }

                        C.ComboBox {
                            help: qsTr("Where the game's sound plays. Auto follows the system's default output.")
                            id: audioOutDevice
                            Layout.preferredWidth: Math.round(400 * root.ui)
                            popup.x: (width - popup.width) / 2
                            popup.width: Math.round(700 * root.ui)
                            popup.font.pixelSize: 16
                            firstInFocusChain: true
                            model: [qsTr("Auto")].concat(Chiaki.settings.availableAudioOutDevices)
                            currentIndex: Math.max(0, model.indexOf(Chiaki.settings.audioOutDevice))
                            onActivated: (index) => Chiaki.settings.audioOutDevice = index ? model[index] : ""
                            KeyNavigation.down: audioInDevice
                            KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: Auto")
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Input Device")
                        }

                        C.ComboBox {
                            help: qsTr("The microphone used for voice chat. Auto follows the system's default input.")
                            id: audioInDevice
                            Layout.preferredWidth: Math.round(400 * root.ui)
                            popup.x: (width - popup.width) / 2
                            popup.width: Math.round(700 * root.ui)
                            popup.font.pixelSize: 16
                            model: [qsTr("Auto")].concat(Chiaki.settings.availableAudioInDevices)
                            currentIndex: Math.max(0, model.indexOf(Chiaki.settings.audioInDevice))
                            onActivated: (index) => Chiaki.settings.audioInDevice = index ? model[index] : ""
                            KeyNavigation.up: audioOutDevice
                            KeyNavigation.down: audioBufferSizeSlider
                            KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: Auto")
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Audio Buffer Size")
                        }

                        C.Slider {
                            help: qsTr("How much sound is held back before playing. Smaller lowers the delay; raise it if the audio crackles.")
                            id: audioBufferSizeSlider
                            Layout.preferredWidth: Math.round(250 * root.ui)
                            from: 1
                            to: 10
                            stepSize: 1
                            value: Chiaki.settings.audioBufferSize / 1920 ? (Chiaki.settings.audioBufferSize / 1920) : 5
                            onMoved: Chiaki.settings.audioBufferSize = value * 1920;
                            KeyNavigation.up: audioInDevice

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: {
                                    (parent.value * 10).toFixed(0) + qsTr(" ms")
                                }
                            }
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: 50 ms")
                            defaultValue: 5
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Audio Volume")
                        }

                        C.Slider {
                            help: qsTr("Volume of the game's sound in Farplay, separate from the system volume.")
                            Layout.preferredWidth: Math.round(250 * root.ui)
                            from: 0
                            to: 128
                            stepSize: 1
                            value: Chiaki.settings.audioVolume
                            onMoved: Chiaki.settings.audioVolume = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: {
                                    ((parent.value / 128.0) * 100).toFixed(0) + qsTr("% volume")
                                }
                            }
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: 100%")
                            defaultValue: 128
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Start With Microphone On")
                        }

                        C.CheckBox {
                            help: qsTr("Starts every session with the microphone on. Otherwise you unmute it from the stream menu.")
                            checked: Chiaki.settings.startMicUnmuted
                            onToggled: Chiaki.settings.startMicUnmuted = checked
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Speech Processing")
                            visible: typeof Chiaki.settings.speechProcessing !== "undefined"
                        }

                        C.CheckBox {
                            help: qsTr("Cleans up your microphone before it is sent: removes background noise and the echo of the game's sound.")
                            text: qsTr("Remove noise and echo from the microphone")
                            checked: Chiaki.settings.speechProcessing
                            onToggled: Chiaki.settings.speechProcessing = !Chiaki.settings.speechProcessing
                            visible: typeof Chiaki.settings.speechProcessing !== "undefined"
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                            visible: typeof Chiaki.settings.speechProcessing !== "undefined"
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Noise Suppression")
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                        }

                        C.Slider {
                            help: qsTr("How strongly background noise is removed from the microphone. Higher removes more but can thin your voice.")
                            Layout.preferredWidth: Math.round(250 * root.ui)
                            from: 0
                            to: 60
                            stepSize: 1
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                            value: Chiaki.settings.noiseSuppressLevel
                            onMoved: Chiaki.settings.noiseSuppressLevel = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: qsTr("%1 dB").arg(parent.value)
                            }
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: 6 dB")
                            defaultValue: 6
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Echo Suppression")
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                        }

                        C.Slider {
                            help: qsTr("How strongly the game's sound is removed from the microphone when it comes out of speakers.")
                            Layout.preferredWidth: Math.round(250 * root.ui)
                            from: 0
                            to: 60
                            stepSize: 1
                            value: Chiaki.settings.echoSuppressLevel
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                            onMoved: Chiaki.settings.echoSuppressLevel = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: qsTr("%1 dB").arg(parent.value)
                            }
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: 30 dB")
                            defaultValue: 30
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Weak Connection Warning")
                        }

                        C.Slider {
                            help: qsTr("Warns you during play when at least this share of packets is being lost. Set to 0 to never warn.")
                            Layout.preferredWidth: Math.round(250 * root.ui)
                            from: 0
                            to: 100
                            stepSize: 1
                            value: Chiaki.settings.wifiDroppedNotif
                            onMoved: Chiaki.settings.wifiDroppedNotif = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: qsTr("from %1% lost").arg(parent.value)
                            }
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: 3%")
                            defaultValue: 3
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Highest Packet Loss Reported")
                        }

                        C.Slider {
                            help: qsTr("The most packet loss reported back to the console. A lower cap keeps the console from lowering quality too eagerly.")
                            Layout.preferredWidth: Math.round(250 * root.ui)
                            from: 0
                            to: 100
                            stepSize: 1
                            value: Chiaki.settings.packetLossReportedMax
                            onMoved: Chiaki.settings.packetLossReportedMax = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: qsTr("%1% packet loss").arg(parent.value)
                            }
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: 5%")
                            defaultValue: 5
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Request Fresh Frame After Errors")
                        }

                        C.CheckBox {
                            help: qsTr("Asks the console for a fresh full frame when a damaged one can't be repaired. Clears artifacts sooner, with a brief hitch.")
                            checked: Chiaki.settings.iDROnFECFailureEnabled
                            onToggled: Chiaki.settings.iDROnFECFailureEnabled = !Chiaki.settings.iDROnFECFailureEnabled
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Automatic Quality")
                        }

                        C.CheckBox {
                            help: qsTr("Measures the connection each time you connect and asks for a lower resolution and bitrate than your stream settings when it looks slow, or when earlier sessions with that console kept losing packets. Never asks for more than your settings.")
                            checked: Chiaki.settings.autoQualityEnabled
                            onToggled: Chiaki.settings.autoQualityEnabled = !Chiaki.settings.autoQualityEnabled
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Report Lasting Packet Loss In Full")
                        }

                        C.CheckBox {
                            help: qsTr("Lifts the cap above while packets keep getting lost for seconds, so the console lowers its bitrate to what the connection carries. Single bursts stay capped.")
                            checked: Chiaki.settings.packetLossAdaptiveEnabled
                            onToggled: Chiaki.settings.packetLossAdaptiveEnabled = !Chiaki.settings.packetLossAdaptiveEnabled
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Show Stream Stats While Playing")
                        }

                        C.CheckBox {
                            help: qsTr("Keeps bitrate, packet loss and dropped frames on screen while you play.")
                            lastInFocusChain: true
                            checked: Chiaki.settings.showStreamStats
                            onToggled: Chiaki.settings.showStreamStats = !Chiaki.settings.showStreamStats
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                        }
                    }
                }
            }

            Item {
                // Consoles
                Flickable {
                    id: consolesFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, consolesLayout.width)
                    contentHeight: consolesLayout.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: consolesFlick.contentHeight > consolesFlick.height
                    }
                    ColumnLayout {
                        id: consolesLayout
                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                        }
                        spacing: Math.round(14 * root.ui)

                        C.Button {
                            help: qsTr("Pair a console with Farplay by its address and the 8-digit code from its Remote Play settings.")
                            id: registerNewButton
                            Layout.alignment: Qt.AlignLeft
                            Layout.topMargin: 10
                            leftPadding: 30
                            rightPadding: 30
                            firstInFocusChain: true
                            text: qsTr("Register a Console")
                            onClicked: root.showRegistDialog("255.255.255.255", true)
                            Material.roundedScale: root.corner
                        }

                        C.Button {
                            help: qsTr("For a console on another network or behind a VPN, which doesn't show up by itself.")
                            Layout.alignment: Qt.AlignLeft
                            text: qsTr("Add a Console by Address")
                            onClicked: root.showManualHostDialog()
                        }

                        Label {
                            id: consolesLabel
                            Layout.alignment: Qt.AlignLeft
                            Layout.topMargin: Math.round(14 * root.ui)
                            text: qsTr("Registered Consoles")
                            font.bold: true
                            font.pixelSize: Math.round(19 * root.ui)
                        }

                        Label {
                            visible: Chiaki.settings.registeredHosts.length === 0
                            text: qsTr("None yet. Register one here, or choose a console on the main screen and connect.")
                            color: theme.muted
                            font.pixelSize: Math.round(15 * root.ui)
                        }

                        ListView {
                            id: consolesView
                            Layout.alignment: Qt.AlignLeft
                            Layout.preferredHeight: Math.min(count, 3) * Math.round(88 * root.ui)
                            onCountChanged: {
                                consolesView.contentHeight = consolesView.count * Math.round(88 * root.ui) + consolesView.anchors.topMargin;
                            }
                            keyNavigationEnabled: false
                            width: Math.round(760 * root.ui)
                            ScrollBar.vertical: C.ScrollBar {
                                id: consolesScrollbar
                                policy: ScrollBar.AlwaysOn
                                visible: consolesView.contentHeight > consolesView.height
                            }
                            clip: true
                            model: Chiaki.settings.registeredHosts
                            delegate: ItemDelegate {
                                height: Math.round(88 * root.ui)
                                width: ListView.view ? ListView.view.width : 0
                                hoverEnabled: false

                                // A card per console: who it is on the left, what you can do on the right.
                                background: Rectangle {
                                    anchors {
                                        fill: parent
                                        topMargin: Math.round(5 * root.ui)
                                        bottomMargin: Math.round(5 * root.ui)
                                    }
                                    radius: root.corner
                                    color: Qt.alpha(theme.foreground, 0.06)
                                    border.color: theme.border
                                }
                                contentItem: Item {}

                                Column {
                                    anchors {
                                        left: parent.left
                                        leftMargin: Math.round(24 * root.ui)
                                        verticalCenter: parent.verticalCenter
                                    }
                                    spacing: Math.round(3 * root.ui)

                                    Label {
                                        text: modelData.name
                                        font.bold: true
                                        font.pixelSize: Math.round(18 * root.ui)
                                    }

                                    Label {
                                        text: (modelData.ps5 ? "PlayStation 5" : "PlayStation 4") + "  ·  " + (Chiaki.settings.streamerMode ? qsTr("ID hidden") : modelData.mac)
                                        color: theme.muted
                                        font.pixelSize: Math.round(14 * root.ui)
                                    }
                                }

                                CheckBox {
                                    property bool firstInFocusChain: false
                                    property bool lastInFocusChain: false
                                    property bool lastDownInFocusChain: index > consolesView.count + hiddenConsolesView.count - 2

                                    id: autoConnectButton
                                    anchors {
                                        right: deleteConsoleButton.left
                                        verticalCenter: parent.verticalCenter
                                        rightMargin: Math.round(24 * root.ui)
                                    }
                                    text: qsTr("Connect on start")
                                    checked: Chiaki.settings.autoConnectMac == modelData.mac
                                    onToggled: Chiaki.settings.autoConnectMac = checked ? modelData.mac : "";
                                    font.pixelSize: Math.round(15 * root.ui)
                                    spacing: Math.round(10 * root.ui)
                                    indicator: C.SwitchIndicator { control: autoConnectButton }

                                    Keys.onPressed: (event) => {
                                        switch (event.key) {
                                        case Qt.Key_Right:
                                            if (!lastInFocusChain) {
                                                let item = nextItemInFocusChain();
                                                if (item)
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                event.accepted = true;
                                            }
                                            break;
                                        case Qt.Key_Up:
                                            if (!firstInFocusChain) {
                                                let item = nextItemInFocusChain(false);
                                                if (item) {
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                    dialog.ensureItemVisibleInFlick(consolesView, item);
                                                }
                                                let count = index > 0 ? 2: 0;
                                                for(var i = 0; i < count; i++)
                                                {
                                                    let item2 = item.nextItemInFocusChain(false);
                                                    if (item)
                                                    {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(consolesView, item);
                                                        item = item2;
                                                    }
                                                }
                                                event.accepted = true;
                                            }
                                            break;
                                        case Qt.Key_Down:
                                            if (!lastDownInFocusChain) {
                                                let item = nextItemInFocusChain();
                                                if (item) {
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                    dialog.ensureItemVisibleInFlick(consolesView, item);
                                                }
                                                let count = 2;
                                                for(var i = 0; i < count; i++)
                                                {
                                                    let item2 = item.nextItemInFocusChain();
                                                    if (item)
                                                    {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(consolesView, item);
                                                        item = item2;
                                                    }
                                                }
                                                event.accepted = true;
                                            }
                                            break;
                                        case Qt.Key_Return:
                                            if (visualFocus) {
                                                toggle();
                                                toggled();
                                            }
                                            event.accepted = true;
                                            break;
                                        }
                                    }
                                }

                                C.PlainPill {
                                    property bool firstInFocusChain: false
                                    property bool lastInFocusChain: index > consolesView.count + hiddenConsolesView.count - 2

                                    Component.onDestruction: {
                                        if (visualFocus) {
                                            let item = nextItemInFocusChain();
                                            if (item)
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                        }
                                    }
                                    Keys.onPressed: (event) => {
                                        switch (event.key) {
                                            case Qt.Key_Left:
                                                if (!firstInFocusChain) {
                                                    let item = nextItemInFocusChain(false);
                                                    if (item)
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Up:
                                                if (!firstInFocusChain)
                                                {
                                                    let item = nextItemInFocusChain(false);
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(consolesView, item);
                                                    }
                                                    let count = 2;
                                                    for(var i = 0; i < count; i++)
                                                    {
                                                        let item2 = item.nextItemInFocusChain(false);
                                                        if (item)
                                                        {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            dialog.ensureItemVisibleInFlick(consolesView, item);
                                                            item = item2;
                                                        }
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Down:
                                                if (!lastInFocusChain) {
                                                    let item = nextItemInFocusChain();
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(consolesView, item);
                                                    }
                                                    let count = index < consolesView.count - 1 ? 2: 0;
                                                    for(var i = 0; i < count; i++)
                                                    {
                                                        let item2 = item.nextItemInFocusChain();
                                                        if (item)
                                                        {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            dialog.ensureItemVisibleInFlick(consolesView, item);
                                                            item = item2;
                                                        }
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Return:
                                                if (visualFocus) {
                                                    clicked();
                                                }
                                                event.accepted = true;
                                                break;
                                        }
                                    }
                                    anchors {
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                        rightMargin: Math.round(22 * root.ui)
                                    }
                                    id: deleteConsoleButton
                                    danger: true
                                    text: qsTr("Delete")
                                    onClicked: root.showConfirmDialog(qsTr("Delete Console"), qsTr("Remove this console's registration?\nYou would have to register it again to connect."), () => Chiaki.settings.deleteRegisteredHost(index));
                                }
                            }
                        }

                        Label {
                            id: hiddenConsolesLabel
                            Layout.alignment: Qt.AlignLeft
                            Layout.topMargin: Math.round(14 * root.ui)
                            text: qsTr("Hidden Consoles")
                            font.bold: true
                            font.pixelSize: Math.round(19 * root.ui)
                        }
                        Label {
                            visible: Chiaki.hiddenHosts.length === 0
                            text: qsTr("None. Consoles you hide on the main screen are listed here, to bring back.")
                            color: theme.muted
                            font.pixelSize: Math.round(15 * root.ui)
                        }

                        ListView {
                            id: hiddenConsolesView
                            Layout.alignment: Qt.AlignLeft
                            keyNavigationEnabled: false
                            Layout.preferredHeight: Math.min(count, 3) * Math.round(88 * root.ui)
                            onCountChanged: {
                                hiddenConsolesView.contentHeight = hiddenConsolesView.count * Math.round(88 * root.ui) + hiddenConsolesView.anchors.topMargin;
                            }
                            clip: true
                            width: Math.round(760 * root.ui)
                            ScrollBar.vertical: C.ScrollBar {
                                id: hiddenConsolesScrollbar
                                policy: ScrollBar.AlwaysOn
                                visible: hiddenConsolesView.contentHeight > hiddenConsolesView.height
                            }
                            model: Chiaki.hiddenHosts
                            delegate: ItemDelegate {
                                height: Math.round(88 * root.ui)
                                width: ListView.view ? ListView.view.width : 0
                                hoverEnabled: false

                                // A card per console: who it is on the left, what you can do on the right.
                                background: Rectangle {
                                    anchors {
                                        fill: parent
                                        topMargin: Math.round(5 * root.ui)
                                        bottomMargin: Math.round(5 * root.ui)
                                    }
                                    radius: root.corner
                                    color: Qt.alpha(theme.foreground, 0.06)
                                    border.color: theme.border
                                }
                                contentItem: Item {}

                                Column {
                                    anchors {
                                        left: parent.left
                                        leftMargin: Math.round(24 * root.ui)
                                        verticalCenter: parent.verticalCenter
                                    }
                                    spacing: Math.round(3 * root.ui)

                                    Label {
                                        text: modelData.name
                                        font.bold: true
                                        font.pixelSize: Math.round(18 * root.ui)
                                    }

                                    Label {
                                        text: Chiaki.settings.streamerMode ? qsTr("ID hidden") : modelData.mac
                                        color: theme.muted
                                        font.pixelSize: Math.round(14 * root.ui)
                                    }
                                }

                                C.PlainPill {
                                    property bool firstInFocusChain: false
                                    property bool lastInFocusChain: index > hiddenConsolesView.count - 2

                                    Component.onDestruction: {
                                        if (visualFocus) {
                                            let item = nextItemInFocusChain();
                                            if (item)
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                        }
                                    }
                                    Keys.onPressed: (event) => {
                                        switch (event.key) {
                                            case Qt.Key_Up:
                                                if (!firstInFocusChain)
                                                {
                                                    let item = nextItemInFocusChain(false);
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(hiddenConsolesView, item);
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Down:
                                                if (!lastInFocusChain) {
                                                    let item = nextItemInFocusChain();
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(hiddenConsolesView, item);
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Return:
                                                if (visualFocus) {
                                                    clicked();
                                                }
                                                event.accepted = true;
                                                break;
                                        }
                                    }
                                    anchors {
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                        rightMargin: Math.round(22 * root.ui)
                                    }
                                    text: qsTr("Show Again")
                                    onClicked: root.showConfirmDialog(qsTr("Show Console"), qsTr("Show this console on the main screen again?"), () => Chiaki.unhideHost(modelData.mac));
                                }
                            }
                        }
                    }
                }
            }

            Item {
                // Keys
                id: controllerMapping
                Flickable {
                    id: keysFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, keysGrid.width)
                    contentHeight: keysGrid.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    function ensureItemVisible(item) {
                        if (!item)
                            return;
                        const top = item.mapToItem(keysGrid, 0, 0).y;
                        const bottom = top + item.height;
                        if (top < contentY)
                            contentY = top;
                        else if (bottom > contentY + height)
                            contentY = bottom - height;
                    }
                    ScrollBar.vertical: C.ScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: keysFlick.contentHeight > keysFlick.height
                    }
                    GridLayout {
                        id: keysGrid
                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                        }
                        columns: 3
                        rowSpacing: Math.round(8 * root.ui)
                        columnSpacing: Math.round(28 * root.ui)

                        C.PlainPill {
                            id: resetAllKeys
                            property string help: qsTr("Puts every key back to its default button.")
                            text: qsTr("Reset All Keys")
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            property bool firstInFocusChain: true
                            property bool lastInFocusChain: false
                            onClicked: Chiaki.settings.clearKeyMapping()
                            onActiveFocusChanged: if (activeFocus) keysFlick.ensureItemVisible(this)

                            Component.onDestruction: {
                                if (visualFocus) {
                                    let item = nextItemInFocusChain();
                                    if (item)
                                        item.forceActiveFocus(Qt.TabFocusReason);
                                }
                            }
                            Keys.onPressed: (event) => {
                                switch (event.key) {
                                case Qt.Key_Down:
                                    if (!lastInFocusChain) {
                                        let item = nextItemInFocusChain();
                                        if (item) {
                                            item.forceActiveFocus(Qt.TabFocusReason);
                                            keysFlick.ensureItemVisible(item);
                                        }
                                        for(var i = 0; i < 3; i++)
                                        {
                                            let item2 = item.nextItemInFocusChain();
                                            if (item)
                                            {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                                item = item2;
                                            }
                                        }
                                        event.accepted = true;
                                    }
                                    break;
                                case Qt.Key_Right:
                                    if (!lastInFocusChain) {
                                        let item = nextItemInFocusChain();
                                        if (item) {
                                            item.forceActiveFocus(Qt.TabFocusReason);
                                            keysFlick.ensureItemVisible(item);
                                        }
                                        event.accepted = true;
                                    }
                                    break;
                                case Qt.Key_Return:
                                    if (visualFocus) {
                                        clicked();
                                    }
                                    event.accepted = true;
                                    break;
                                }
                            }
                        }

                        CheckBox {
                            id: keyboardSwitch
                            property string help: qsTr("Lets the keys below stand in for a controller's buttons during play.")
                            text: qsTr("Use the keyboard as a controller")
                            spacing: Math.round(10 * root.ui)
                            indicator: C.SwitchIndicator { control: keyboardSwitch }
                            checked: {
                                Chiaki.settings.keyboardEnabled
                            }
                            onToggled: Chiaki.settings.keyboardEnabled = checked
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            property bool firstInFocusChain: false
                            property bool lastInFocusChain: false
                            onActiveFocusChanged: if (activeFocus) keysFlick.ensureItemVisible(this)

                            Component.onDestruction: {
                                if (visualFocus) {
                                    let item = nextItemInFocusChain();
                                    if (item)
                                        item.forceActiveFocus(Qt.TabFocusReason);
                                }
                            }
                            Keys.onPressed: (event) => {
                                switch (event.key) {
                                    case Qt.Key_Left:
                                        if (!firstInFocusChain) {
                                            let item = nextItemInFocusChain(false);
                                            if (item) {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                            }
                                            event.accepted = true;
                                        }
                                        break;
                                    case Qt.Key_Right:
                                        if  (!lastInFocusChain) {
                                            let item = nextItemInFocusChain();
                                            if (item) {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                            }
                                            event.accepted = true;
                                        }
                                        break;
                                    case Qt.Key_Down:
                                        if (!lastInFocusChain) {
                                            let item = nextItemInFocusChain();
                                            if (item) {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                            }
                                            for(var i = 0; i < 3; i++)
                                            {
                                                let item2 = item.nextItemInFocusChain();
                                                if (item)
                                                {
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                    keysFlick.ensureItemVisible(item);
                                                    item = item2;
                                                }
                                            }
                                            event.accepted = true;
                                        }
                                        break;
                                    case Qt.Key_Return:
                                        if (visualFocus) {
                                            toggle();
                                            toggled();
                                        }
                                        event.accepted = true;
                                        break;
                                }
                            }
                        }
                        CheckBox {
                            id: mouseSwitch
                            property string help: qsTr("Dragging and clicking on the stream act as the controller's touchpad.")
                            text: qsTr("Use the mouse as the touchpad")
                            spacing: Math.round(10 * root.ui)
                            indicator: C.SwitchIndicator { control: mouseSwitch }
                            checked: {
                                Chiaki.settings.mouseTouchEnabled
                            }
                            onToggled: Chiaki.settings.mouseTouchEnabled = checked
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            property bool firstInFocusChain: false
                            property bool lastInFocusChain: false
                            onActiveFocusChanged: if (activeFocus) keysFlick.ensureItemVisible(this)

                            Component.onDestruction: {
                                if (visualFocus) {
                                    let item = nextItemInFocusChain();
                                    if (item)
                                        item.forceActiveFocus(Qt.TabFocusReason);
                                }
                            }
                            Keys.onPressed: (event) => {
                                switch (event.key) {
                                    case Qt.Key_Left:
                                        if (!firstInFocusChain) {
                                            let item = nextItemInFocusChain(false);
                                            if (item) {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                            }
                                            event.accepted = true;
                                        }
                                        break;
                                    case Qt.Key_Down:
                                        if (!lastInFocusChain) {
                                            let item = nextItemInFocusChain();
                                            if (item) {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                            }
                                            for(var i = 0; i < 3; i++)
                                            {
                                                let item2 = item.nextItemInFocusChain();
                                                if (item)
                                                {
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                    keysFlick.ensureItemVisible(item);
                                                    item = item2;
                                                }
                                            }
                                            event.accepted = true;
                                        }
                                        break;
                                    case Qt.Key_Return:
                                        if (visualFocus) {
                                            toggle();
                                            toggled();
                                        }
                                        event.accepted = true;
                                        break;
                                }
                            }
                        }
                        Repeater {
                            id: chiakiKeys
                            model: Chiaki.settings.controllerMapping

                            RowLayout {
                                spacing: Math.round(16 * root.ui)

                                // The controller button, drawn rather than named.
                                Item {
                                    Layout.preferredWidth: Math.round(70 * root.ui)
                                    Layout.preferredHeight: padIcon.implicitHeight

                                    C.PadIcon {
                                        id: padIcon
                                        anchors {
                                            right: parent.right
                                            verticalCenter: parent.verticalCenter
                                        }
                                        name: modelData.buttonName
                                    }
                                }

                                C.PlainPill {
                                    property bool firstInFocusChain: false
                                    property bool lastInFocusChain: index == (chiakiKeys.count - 1)
                                    Layout.preferredWidth: Math.round(170 * root.ui)
                                    text: modelData.keyName
                                    onActiveFocusChanged: if (activeFocus) keysFlick.ensureItemVisible(this)
                                    Component.onDestruction: {
                                        if (visualFocus) {
                                            let item = nextItemInFocusChain();
                                            if (item)
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                        }
                                    }
                                    onClicked: {
                                        keyDialog.show({
                                            value: modelData.buttonValue,
                                            mappingIndex: index,
                                            callback: (name) => text = name,
                                        });
                                    }
                                    Keys.onPressed: (event) => {
                                        switch (event.key) {
                                            case Qt.Key_Left:
                                                if (!firstInFocusChain && ((index % 3) != 0)) {
                                                    let item = nextItemInFocusChain(false);
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        keysFlick.ensureItemVisible(item);
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Right:
                                                if  (!lastInFocusChain && (index % 3) != 2) {
                                                    let item = nextItemInFocusChain();
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        keysFlick.ensureItemVisible(item);
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Up:
                                                if (!firstInFocusChain)
                                                {
                                                    let item = nextItemInFocusChain(false);
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        keysFlick.ensureItemVisible(item);
                                                    }
                                                    for(var i = 0; i < 3; i++)
                                                    {
                                                        let item2 = item.nextItemInFocusChain(false);
                                                        if (item)
                                                        {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            keysFlick.ensureItemVisible(item);
                                                            item = item2;
                                                        }
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Down:
                                                if (!lastInFocusChain && index < (chiakiKeys.count - 3)) {
                                                    let item = nextItemInFocusChain();
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        keysFlick.ensureItemVisible(item);
                                                    }
                                                    for(var i = 0; i < 3; i++)
                                                    {
                                                        let item2 = item.nextItemInFocusChain();
                                                        if (item)
                                                        {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            keysFlick.ensureItemVisible(item);
                                                            item = item2;
                                                        }
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Return:
                                                if (visualFocus) {
                                                    clicked();
                                                }
                                                break;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Item {
                // Controllers
                Flickable {
                    id: controllersFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, controllersLayout.width)
                    contentHeight: controllersLayout.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        id: controllersScrollbar
                        policy: ScrollBar.AlwaysOn
                        visible: controllersFlick.contentHeight > controllersFlick.height
                    }
                    ColumnLayout {
                        id: controllersLayout
                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                        }
                        spacing: Math.round(12 * root.ui)

                        // What is connected right now: its name, how it is linked, its power.
                        ColumnLayout {
                            Layout.bottomMargin: Math.round(10 * root.ui)
                            spacing: Math.round(10 * root.ui)

                            Repeater {
                                model: Chiaki.controllers

                                Rectangle {
                                    id: padCard
                                    required property var modelData
                                    readonly property bool bluetooth: modelData.bluetooth === true
                                    readonly property int battery: modelData.batteryPercent !== undefined ? modelData.batteryPercent : -1
                                    readonly property string link: modelData.bluetooth === undefined ? ""
                                                                 : bluetooth ? qsTr("Bluetooth") : qsTr("USB")
                                    readonly property string power: modelData.charging === true ? qsTr("charging")
                                                                  : battery >= 0 ? qsTr("battery %1%").arg(battery) : ""
                                    Layout.preferredWidth: Math.round(760 * root.ui)
                                    implicitHeight: padColumn.implicitHeight + Math.round(32 * root.ui)
                                    radius: root.corner
                                    color: Qt.alpha(theme.foreground, 0.06)
                                    border.color: theme.border

                                    ColumnLayout {
                                        id: padColumn
                                        anchors {
                                            left: parent.left
                                            right: parent.right
                                            verticalCenter: parent.verticalCenter
                                            leftMargin: Math.round(24 * root.ui)
                                            rightMargin: Math.round(24 * root.ui)
                                        }
                                        spacing: Math.round(3 * root.ui)

                                        Label {
                                            Layout.fillWidth: true
                                            text: padCard.modelData.name || qsTr("Controller")
                                            font.bold: true
                                            font.pixelSize: Math.round(18 * root.ui)
                                            elide: Text.ElideRight
                                        }

                                        Label {
                                            Layout.fillWidth: true
                                            text: [padCard.link, padCard.power].filter(part => part !== "").join("  ·  ")
                                            visible: text !== ""
                                            color: theme.muted
                                            font.pixelSize: Math.round(14 * root.ui)
                                            elide: Text.ElideRight
                                        }

                                        Label {
                                            Layout.fillWidth: true
                                            visible: padCard.bluetooth && (padCard.modelData.dualSense === true || padCard.modelData.dualSenseEdge === true)
                                            text: qsTr("Over Bluetooth the controller rumbles; detailed haptics need a USB connection to this computer.")
                                            color: theme.muted
                                            font.pixelSize: Math.round(14 * root.ui)
                                            wrapMode: Text.WordWrap
                                        }
                                    }
                                }
                            }

                            Label {
                                visible: Chiaki.controllers.length === 0
                                text: qsTr("No controller connected.")
                                color: theme.muted
                                font.pixelSize: Math.round(15 * root.ui)
                            }
                        }

                        C.Button {
                            help: qsTr("Remap the buttons of a connected controller. Press a button on it to choose which one.")
                            Layout.alignment: Qt.AlignLeft
                            id: controllerMappingChange
                            firstInFocusChain: true
                            text: qsTr("Change Controller Mapping")
                            onClicked: controllerMappingDialog.show({
                                reset: false
                            });
                        }
                        C.Button {
                            help: qsTr("Puts a controller's buttons back to their defaults. Press a button on it to choose which one.")
                            Layout.alignment: Qt.AlignLeft
                            id: controllerMappingReset
                            text: qsTr("Reset Controller Mapping")
                            onClicked: controllerMappingDialog.show({
                                reset: true
                            });
                        }

                        RowLayout {
                            spacing: Math.round(16 * root.ui)
                            Layout.alignment: Qt.AlignLeft
                            Label {
                                Layout.preferredWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Controller in Background")
                            }
                            C.CheckBox {
                                help: qsTr("Keeps sending controller input to the console while another window has the focus.")
                                id: backgroundController
                                text: qsTr("Keep sending input when another window has focus")
                                checked: {
                                    Chiaki.settings.allowJoystickBackgroundEvents
                                }
                                onToggled: Chiaki.settings.allowJoystickBackgroundEvents = checked
                            }

                            C.DefaultLabel {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Default: on")
                            }
                        }
                        RowLayout {
                            spacing: Math.round(16 * root.ui)
                            Layout.alignment: Qt.AlignLeft
                            Label {
                                Layout.preferredWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("D-pad Touchpad Emulation")
                            }
                            C.CheckBox {
                                help: qsTr("Lets controllers without a touchpad send touches and swipes with the D-pad, after the switch combo below.")
                                id: dpadTouch
                                checked: Chiaki.settings.dpadTouchEnabled
                                onToggled: Chiaki.settings.dpadTouchEnabled = !Chiaki.settings.dpadTouchEnabled
                                KeyNavigation.priority: KeyNavigation.BeforeItem
                                KeyNavigation.up: backgroundController
                                KeyNavigation.right: dpadTouch
                                KeyNavigation.down: {
                                    if(touchIncrement.visible)
                                        touchIncrement
                                    else
                                        posButtons
                                }
                            }

                            C.DefaultLabel {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Default: on")
                            }
                        }

                        RowLayout {
                            id: touchIncrementLayout
                            spacing: Math.round(16 * root.ui)
                            Layout.alignment: Qt.AlignLeft
                            visible: Chiaki.settings.dpadTouchEnabled
                            Label {
                                Layout.preferredWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("D-pad Touch Step")
                            }

                            C.Slider {
                                help: qsTr("How far each D-pad press moves the emulated touch. Larger values swipe faster.")
                                id: touchIncrement
                                Layout.preferredWidth: Math.round(250 * root.ui)
                                from: 1
                                to: 1079
                                stepSize: 1
                                value: Chiaki.settings.dpadTouchIncrement
                                onMoved: Chiaki.settings.dpadTouchIncrement = value

                                Label {
                                    anchors {
                                        left: parent.right
                                        verticalCenter: parent.verticalCenter
                                        leftMargin: 10
                                    }
                                    text: qsTr("%1 mm").arg(parent.value / 100)
                                }
                                KeyNavigation.priority: KeyNavigation.BeforeItem
                                KeyNavigation.up: dpadTouch
                                KeyNavigation.down: {
                                    if(dpadShortcut1.visible)
                                        dpadShortcut1
                                    else
                                        posButtons;
                                }
                            }

                            C.DefaultLabel {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                Layout.leftMargin: 100
                                text: qsTr("Default: 0.3 mm")
                                defaultValue: 30
                            }
                        }
                        RowLayout {
                            spacing: Math.round(16 * root.ui)
                            visible: Chiaki.settings.dpadTouchEnabled
                            Layout.alignment: Qt.AlignLeft
                            Label {
                                Layout.preferredWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("D-pad Switch Buttons")
                            }

                            C.ComboBox {
                                help: qsTr("The buttons to press together to switch the D-pad between normal use and touchpad emulation.")
                                id: dpadShortcut1
                                Layout.preferredWidth: Math.round(148 * root.ui)
                                implicitContentWidthPolicy: ComboBox.WidestText
                                firstInFocusChain: false
                                model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Circle"), qsTr("Square"), qsTr("Triangle"), qsTr("D-pad Left"), qsTr("D-pad Right"), qsTr("D-pad Up"), qsTr("D-pad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                currentIndex: Chiaki.settings.dpadTouchShortcut1
                                onActivated: index => Chiaki.settings.dpadTouchShortcut1 = index
                                KeyNavigation.priority: {
                                    if(!popup.visible)
                                        KeyNavigation.BeforeItem
                                    else
                                        KeyNavigation.AfterItem
                                }
                                KeyNavigation.up: touchIncrement
                                KeyNavigation.down: posButtons
                                KeyNavigation.right: dpadShortcut2
                            }

                            C.ComboBox {
                                help: qsTr("The buttons to press together to switch the D-pad between normal use and touchpad emulation.")
                                id: dpadShortcut2
                                Layout.preferredWidth: Math.round(148 * root.ui)
                                implicitContentWidthPolicy: ComboBox.WidestText
                                firstInFocusChain: false
                                model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Circle"), qsTr("Square"), qsTr("Triangle"), qsTr("D-pad Left"), qsTr("D-pad Right"), qsTr("D-pad Up"), qsTr("D-pad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                currentIndex: Chiaki.settings.dpadTouchShortcut2
                                onActivated: index => Chiaki.settings.dpadTouchShortcut2 = index
                                KeyNavigation.priority: {
                                    if(!popup.visible)
                                        KeyNavigation.BeforeItem
                                    else
                                        KeyNavigation.AfterItem
                                }
                                KeyNavigation.up: touchIncrement
                                KeyNavigation.down: posButtons
                                KeyNavigation.left: dpadShortcut1
                                KeyNavigation.right: dpadShortcut3
                            }

                            C.ComboBox {
                                help: qsTr("The buttons to press together to switch the D-pad between normal use and touchpad emulation.")
                                id: dpadShortcut3
                                Layout.preferredWidth: Math.round(148 * root.ui)
                                implicitContentWidthPolicy: ComboBox.WidestText
                                firstInFocusChain: false
                                model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Circle"), qsTr("Square"), qsTr("Triangle"), qsTr("D-pad Left"), qsTr("D-pad Right"), qsTr("D-pad Up"), qsTr("D-pad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                currentIndex: Chiaki.settings.dpadTouchShortcut3
                                onActivated: index => Chiaki.settings.dpadTouchShortcut3 = index
                                KeyNavigation.priority: {
                                    if(!popup.visible)
                                        KeyNavigation.BeforeItem
                                    else
                                        KeyNavigation.AfterItem
                                }
                                KeyNavigation.up: touchIncrement
                                KeyNavigation.down: posButtons
                                KeyNavigation.left: dpadShortcut2
                                KeyNavigation.right: dpadShortcut4
                            }

                            C.ComboBox {
                                help: qsTr("The buttons to press together to switch the D-pad between normal use and touchpad emulation.")
                                id: dpadShortcut4
                                Layout.preferredWidth: Math.round(148 * root.ui)
                                implicitContentWidthPolicy: ComboBox.WidestText
                                firstInFocusChain: false
                                model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Circle"), qsTr("Square"), qsTr("Triangle"), qsTr("D-pad Left"), qsTr("D-pad Right"), qsTr("D-pad Up"), qsTr("D-pad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                currentIndex: Chiaki.settings.dpadTouchShortcut4
                                onActivated: index => Chiaki.settings.dpadTouchShortcut4 = index
                                KeyNavigation.priority: {
                                    if(!popup.visible)
                                        KeyNavigation.BeforeItem
                                    else
                                        KeyNavigation.AfterItem
                                }
                                KeyNavigation.up: touchIncrement
                                KeyNavigation.down: posButtons
                                KeyNavigation.left: dpadShortcut3
                                KeyNavigation.right: dpadShortcut4
                            }

                            C.DefaultLabel {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Default: L1 + R1 + D-pad Up")
                                controls: [dpadShortcut1, dpadShortcut2, dpadShortcut3, dpadShortcut4]
                            }
                        }
                        RowLayout {
                            spacing: Math.round(16 * root.ui)
                            Layout.alignment: Qt.AlignLeft
                            Label {
                                Layout.preferredWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Buttons By Position")
                            }

                            C.CheckBox {
                                help: qsTr("Maps face buttons by where they sit rather than by their letter, so a Nintendo-layout controller matches the PlayStation layout.")
                                id: posButtons
                                text: qsTr("Match buttons by where they sit, not their letter")
                                checked: Chiaki.settings.buttonsByPosition
                                onToggled: Chiaki.settings.buttonsByPosition = checked
                                KeyNavigation.priority: KeyNavigation.BeforeItem
                                KeyNavigation.up: {
                                    if(dpadShortcut1.visible)
                                        dpadShortcut1
                                    else
                                        dpadTouch;
                                }
                                KeyNavigation.down: rumbleHaptics
                                KeyNavigation.right: posButtons
                            }

                            C.DefaultLabel {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Default: off")
                            }
                        }
                        RowLayout {
                            spacing: Math.round(16 * root.ui)
                            Layout.alignment: Qt.AlignLeft
                            Label {
                                Layout.preferredWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Rumble Haptics")
                            }

                            C.ComboBox {
                                help: qsTr("Strength of rumble on controllers without DualSense haptics.")
                                id: rumbleHaptics
                                Layout.preferredWidth: Math.round(400 * root.ui)
                                model: [qsTr("Off"), qsTr("Very Weak"), qsTr("Weak"), qsTr("Normal"), qsTr("Strong"), qsTr("Very Strong")]
                                currentIndex: Chiaki.settings.rumbleHapticsIntensity
                                onActivated: (index) => Chiaki.settings.rumbleHapticsIntensity = index;
                            }

                            C.DefaultLabel {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Default: Normal")
                            }
                        }
                        RowLayout {
                            spacing: Math.round(16 * root.ui)
                            Layout.alignment: Qt.AlignLeft
                            Label {
                                Layout.preferredWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("True Haptics Intensity")
                            }

                            C.Slider {
                                help: qsTr("Strength of the DualSense's detailed haptics. Leave it at the start to use the console's own setting.")
                                id: hapticOverride
                                Layout.preferredWidth: Math.round(250 * root.ui)
                                from: 0
                                to: 2
                                stepSize: 0.1
                                value: Chiaki.settings.hapticOverride
                                onMoved: Chiaki.settings.hapticOverride = value;
                                lastInFocusChain: true
                                Label {
                                    anchors {
                                        left: parent.right
                                        verticalCenter: parent.verticalCenter
                                        leftMargin: 10
                                    }
                                    text: {
                                        if(parent.value > 0.99 && parent.value < 1.01)
                                            qsTr("console setting")
                                        else
                                            (parent.value * 100).toFixed(0) + qsTr(" % console setting")
                                    }
                                }
                            }

                            C.DefaultLabel {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                Layout.leftMargin: 250
                                text: qsTr("Default: the console's own setting")
                                defaultValue: 1
                            }
                        }
                    }
                }
            }

            Item {
                // Remote (PSN and Hole Punching)
                Flickable {
                    id: remoteFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, remoteGrid.width)
                    contentHeight: remoteGrid.y + remoteGrid.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: remoteFlick.contentHeight > remoteFlick.height
                    }
                    GridLayout {
                        id: remoteGrid
                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                            topMargin: 30
                        }
                        columns: 3
                        rowSpacing: 20
                        columnSpacing: 10

                        // Who is signed in, or that nobody is.
                        RowLayout {
                            Layout.columnSpan: 3
                            Layout.bottomMargin: Math.round(8 * root.ui)
                            spacing: Math.round(14 * root.ui)

                            C.Avatar {
                                implicitWidth: Math.round(76 * root.ui)
                                source: resetPsnTokens.visible && !Chiaki.settings.streamerMode ? Chiaki.settings.psnAvatarUrl : ""
                                name: resetPsnTokens.visible && !Chiaki.settings.streamerMode ? Chiaki.settings.psnOnlineId : ""
                            }

                            ColumnLayout {
                                spacing: Math.round(2 * root.ui)

                                Label {
                                    text: !resetPsnTokens.visible ? qsTr("Not signed in")
                                        : Chiaki.settings.streamerMode ? qsTr("Signed in")
                                        : Chiaki.settings.psnOnlineId ? Chiaki.settings.psnOnlineId
                                        : qsTr("Signed in")
                                    font.pixelSize: Math.round(22 * root.ui)
                                    font.bold: true
                                }

                                Label {
                                    text: resetPsnTokens.visible
                                        ? qsTr("Signed in to PlayStation Network. Your consoles register without a code: choose one on the main screen and connect.")
                                        : qsTr("Sign in to register consoles without a code and to play away from home.")
                                    color: theme.muted
                                    font.pixelSize: Math.round(14 * root.ui)
                                }
                            }
                        }

                        C.Button {
                            help: qsTr("Sign in to PlayStation Network to register consoles without a code and to play away from home without port forwarding.")
                            id: openPsnLogin
                            firstInFocusChain: visible
                            Layout.alignment: Qt.AlignLeft
                            Layout.columnSpan: 3

                            text: qsTr("Sign in to PSN")
                            onClicked: {
                                root.showPSNTokenDialog(false)
                            }
                            Material.roundedScale: root.corner
                            visible: !Chiaki.settings.psnRefreshToken || !Chiaki.settings.psnAuthToken || !Chiaki.settings.psnAuthTokenExpiry || !Chiaki.settings.psnAccountId
                        }

                        C.Button {
                            help: qsTr("Asks PlayStation Network again for your consoles, for playing away from home.")
                            Layout.alignment: Qt.AlignLeft
                            Layout.columnSpan: 3
                            text: qsTr("Refresh Consoles from PSN")
                            visible: resetPsnTokens.visible
                            onClicked: Chiaki.refreshPsnToken()
                        }

                        C.Button {
                            help: qsTr("Signs Farplay out of PlayStation Network. Consoles you registered stay registered.")
                            id: resetPsnTokens
                            leftPadding: 30
                            rightPadding: 30
                            text: qsTr("Sign out of PSN")
                            firstInFocusChain: !openPsnLogin.visible
                            Layout.alignment: Qt.AlignLeft
                            Layout.columnSpan: 3
                            onClicked: {
                                Chiaki.settings.psnRefreshToken = ""
                                Chiaki.settings.psnAuthToken = ""
                                Chiaki.settings.psnAuthTokenExpiry = ""
                                Chiaki.settings.psnAccountId = ""
                                openPsnLogin.forceActiveFocus(Qt.TabFocusReason);
                            }
                            Material.roundedScale: root.corner
                            visible: Chiaki.settings.psnRefreshToken && Chiaki.settings.psnAuthToken && Chiaki.settings.psnAuthTokenExpiry && Chiaki.settings.psnAccountId
                        }


                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Port Guessing")
                        }

                        C.CheckBox {
                            help: qsTr("Always guesses ports when connecting over the internet, instead of only when the router seems to need it. Try it if remote connections fail.")
                            id: holePunchGuessingCheckbox
                            text: qsTr("Always guess ports for remote connections")
                            checked: Chiaki.settings.portGuessingEnabled
                            onToggled: Chiaki.settings.portGuessingEnabled = checked
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Ports to Try")
                        }

                        C.Slider {
                            help: qsTr("How many ports are tried when guessing. More tries connect through stricter routers but take longer.")
                            id: portGuessCountSlider
                            Layout.preferredWidth: Math.round(250 * root.ui)
                            from: 0
                            to: 75
                            stepSize: 1
                            value: Chiaki.settings.portGuessCount
                            onMoved: Chiaki.settings.portGuessCount = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: parent.value + qsTr(" guesses")
                            }
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: 75")
                            defaultValue: 75
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Connections at Once")
                        }

                        C.Slider {
                            help: qsTr("How many connections are opened at once while guessing ports. Lower it if your router struggles.")
                            id: portGuessSocketSlider
                            Layout.preferredWidth: Math.round(250 * root.ui)
                            from: 0
                            to: 500
                            stepSize: 1
                            value: Chiaki.settings.portGuessSocketCount
                            onMoved: Chiaki.settings.portGuessSocketCount = value
                            lastInFocusChain: true

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: parent.value + qsTr(" sockets")
                            }
                        }

                        C.DefaultLabel {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: 250")
                            defaultValue: 250
                        }
                    }
                }
            }

            Item {
                // Config (Options such as Import/Export and Logging)
                Flickable {
                    id: configFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, configGrid.width)
                    contentHeight: configGrid.y + configGrid.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: configFlick.contentHeight > configFlick.height
                    }
                    GridLayout {
                        id: configGrid
                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                            topMargin: 30
                        }
                        columns: 1
                        rowSpacing: 20
                        columnSpacing: 10

                        Label {
                            text: {
                                if(Chiaki.settings.currentProfile)
                                    qsTr("Current Profile: ") + Chiaki.settings.currentProfile
                                else
                                    qsTr("Current Profile: default")
                            }
                        }

                        C.Button {
                            help: qsTr("Profiles keep separate settings and consoles, for example one per person. Create, switch or delete them here.")
                            id: profile
                            property string searchName: text
                            firstInFocusChain: true
                            text: qsTr("Manage Profiles")
                            onClicked: {
                                root.showProfileDialog()
                            }
                            Material.roundedScale: root.corner
                        }

                    C.Button {
                        help: qsTr("Saves all settings and registered consoles to a file, to move them to another computer or keep a backup.")
                        id: exportButton
                        text: qsTr("Export Settings…")
                        onClicked: {
                            Chiaki.settings.exportSettings();
                        }
                        Material.roundedScale: root.corner
                    }

                    C.Button {
                        help: qsTr("Replaces the current settings with those from an exported file.")
                        id: importButton
                        text: qsTr("Import Settings…")
                        onClicked: {
                            Chiaki.settings.importSettings();
                        }
                        Material.roundedScale: root.corner
                    }

                    C.Button {
                        help: qsTr("Version, authors and license.")
                        id: aboutButton
                        text: qsTr("About Farplay")
                        onClicked: aboutDialog.open()
                        Material.roundedScale: root.corner
                    }

                    C.CheckBox {
                        help: qsTr("Leaves addresses and account details out of the log files, so they are safe to share. On by default.")
                        text: qsTr("Keep personal details out of logs")
                        checked: Chiaki.settings.logSanitize
                        onToggled: Chiaki.settings.logSanitize = checked
                    }

                        C.CheckBox {
                            help: qsTr("Writes far more detail to the log files. Turn it on only while tracking down a problem; it costs performance.")
                            text: qsTr("Verbose logging")
                            checked: Chiaki.settings.logVerbose
                            lastInFocusChain: true
                            onToggled: Chiaki.settings.logVerbose = checked
                        }
                    }
                }
            }
        }

        Connections {
            target: dialog.Window.window
            function onActiveFocusItemChanged() {
                dialog.ensureActiveFocusVisible()
            }
        }

        Item {
            Timer {
                id: lookTimer
                interval: 700
                property var actions: []
                onTriggered: actions.forEach(action => action())
            }

            Timer {
                id: openTimer
                interval: 100
                running: false
                onTriggered: {
                    if(controllerMappingDialog.resetMapping)
                    {
                        if(!Chiaki.controllerMappingDefaultMapping)
                        {
                            quitControllerMapping = false;
                            Chiaki.controllerMappingReset();
                        }
                        controllerMappingDialog.close();
                    }
                    else
                    {
                        controllerMappingChange.forceActiveFocus(Qt.TabFocusReason);
                        root.showControllerMappingDialog();
                        quitControllerMapping = false;
                        controllerMappingDialog.resetFocus = false;
                        controllerMappingDialog.close();
                    }
                }
            }
        }

        Dialog {
            id: aboutDialog
            parent: Overlay.overlay
            // Popups hang off the overlay, outside the themed root, so they carry the palette themselves.
            Material.theme: theme.light ? Material.Light : Material.Dark
            Material.accent: theme.accent
            Material.background: theme.surface
            Material.foreground: theme.foreground
            x: Math.round((root.width - width) / 2)
            y: Math.round((root.height - height) / 2)
            // The overlay has no size of its own here, so the dim takes the root's.
            Overlay.modal: Item {
                Rectangle {
                    width: root.width
                    height: root.height
                    color: Qt.alpha("black", theme.light ? 0.3 : 0.55)
                }

                Behavior on opacity { NumberAnimation { duration: 160 } }
            }
            enter: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
                    NumberAnimation { property: "scale"; from: 0.94; to: 1.0; duration: 220; easing.type: Easing.OutBack }
                }
            }
            exit: Transition {
                NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 120 }
            }
            modal: true
            padding: Math.round(36 * root.ui)
            onAboutToHide: aboutButton.forceActiveFocus(Qt.TabFocusReason)

            background: Rectangle {
                radius: root.corner * 1.5
                color: theme.surface
                border.color: theme.border
            }

            ColumnLayout {
                spacing: Math.round(22 * root.ui)
                onVisibleChanged: if (visible) forceActiveFocus(Qt.TabFocusReason)
                Keys.onReturnPressed: aboutDialog.close()
                Keys.onEscapePressed: aboutDialog.close()

                RowLayout {
                    spacing: Math.round(26 * root.ui)

                    Image {
                        readonly property int side: Math.round(132 * root.ui)
                        Layout.preferredWidth: side
                        Layout.preferredHeight: side
                        sourceSize: Qt.size(side * 2, side * 2)
                        source: "qrc:/icons/farplay.svg"
                    }

                    ColumnLayout {
                        spacing: Math.round(4 * root.ui)

                        Label {
                            text: "Farplay"
                            font.pixelSize: Math.round(40 * root.ui)
                            font.bold: true
                        }

                        Label {
                            text: qsTr("Play your PlayStation from another screen")
                            color: theme.muted
                            font.pixelSize: Math.round(16 * root.ui)
                        }

                        Label {
                            Layout.topMargin: Math.round(6 * root.ui)
                            text: qsTr("Version %1").arg(Qt.application.version)
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: theme.border
                }

                Label {
                    Layout.preferredWidth: Math.round(560 * root.ui)
                    wrapMode: Text.Wrap
                    textFormat: Text.StyledText
                    font.pixelSize: Math.round(15 * root.ui)
                    text: qsTr("Farplay is built on <b>chiaki-ng</b> by Street Pea, which continues <b>Chiaki</b> by Florian Märkl. The connection, streaming and controller support are their work; Farplay adds its own interface, discovery and network handling on top.")
                }

                Label {
                    Layout.preferredWidth: Math.round(560 * root.ui)
                    wrapMode: Text.Wrap
                    color: theme.muted
                    font.pixelSize: Math.round(13 * root.ui)
                    text: qsTr("Free software under the GNU Affero General Public License, version 3: you may use, change and share it, and anyone you share it with must get the source under the same terms. It comes without any warranty. Farplay is not affiliated with or endorsed by Sony Interactive Entertainment; PlayStation is their trademark.")
                }

                C.ActionButton {
                    Layout.alignment: Qt.AlignRight
                    text: qsTr("Close")
                    glyph: "cross"
                    key: "Enter"
                    primary: true
                    onClicked: aboutDialog.close()
                }
            }
        }

        C.PopupPanel {
            id: keyDialog
            focus: false
            property int buttonValue
            property var buttonCallback
            property var keysIndex
            title: qsTr("Key Capture")
            closePolicy: Popup.CloseOnPressOutside
            onOpened: keyLabel.forceActiveFocus(Qt.TabFocusReason)
            onClosed: {
                let item = chiakiKeys.itemAt(keysIndex)
                if(item)
                {
                    let item2 = item.children[1];
                    if(item2)
                        item2.forceActiveFocus(Qt.TabFocusReason);
                }
                keyLabel.focus = false;
                focus = false;
            }

            function show(opts) {
                buttonValue = opts.value;
                buttonCallback = opts.callback;
                keysIndex = opts.mappingIndex;
                open();
            }

            Label {
                id: keyLabel
                focus: true
                text: qsTr("Press the key to use for this button.")
                Keys.onReleased: (event) => {
                    var name = Chiaki.settings.changeControllerKey(keyDialog.buttonValue, event.key);
                    keyDialog.buttonCallback(name);
                    keyDialog.close();
                }
            }
        }

        C.PopupPanel {
            id: controllerMappingDialog
            property bool resetFocus: true
            property bool resetMapping: false
            title: qsTr("Controller Capture")
            closePolicy: Popup.CloseOnPressOutside
            onOpened: {
                controllerLabel.forceActiveFocus(Qt.TabFocusReason);
                Chiaki.beginControllerMapping(resetMapping);
            }
            onClosed: {
                if(resetFocus)
                {
                    if(resetMapping)
                        controllerMappingReset.forceActiveFocus(Qt.TabFocusReason);
                    else
                        controllerMappingChange.forceActiveFocus(Qt.TabFocusReason);
                    focus = false;
                }
                else
                {
                    resetFocus = true;
                    focus = false;
                }
                if(quitControllerMapping)
                    Chiaki.controllerMappingQuit();
                else
                    quitControllerMapping = true;
            }

            function show(opts) {
                resetMapping = opts.reset;
                open();
            }
            Label {
                id: controllerLabel
                text: qsTr("Press any button on the controller you want to set up.")
            }
        }

        C.PopupPanel {
            id: steamControllerMappingDialog
            property bool resetMapping: false
            title: qsTr("Controller Managed by Steam")
            closeKey: "Enter"
            closeGlyph: "cross"
            closePolicy: Popup.NoAutoClose
            onOpened: {
                steamLabel.forceActiveFocus(Qt.TabFocusReason);
            }
            onClosed: {
                if(resetMapping)
                    controllerMappingReset.forceActiveFocus(Qt.TabFocusReason);
                else
                    controllerMappingChange.forceActiveFocus(Qt.TabFocusReason);
                focus = false;
            }

            Label {
                id: steamLabel
                Layout.maximumWidth: Math.round(520 * root.ui)
                wrapMode: Text.Wrap
                text: qsTr("Steam is managing this controller.\nMap it in Steam, or turn off Steam Input for it and try again.")
                Keys.onReturnPressed: steamControllerMappingDialog.close();
                Keys.onEscapePressed: steamControllerMappingDialog.close();
            }
        }

        Connections {
            target: Chiaki

            function onControllerMappingInProgressChanged()
            {
                if(Chiaki.controllerMappingInProgress)
                    openTimer.start();
            }

            function onControllerMappingSteamControllerSelected()
            {
                controllerMappingDialog.resetFocus = false;
                quitControllerMapping = false;
                steamControllerMappingDialog.resetMapping = controllerMappingDialog.resetMapping;
                controllerMappingDialog.close();
                steamControllerMappingDialog.open();
            }
        }
    }
}
