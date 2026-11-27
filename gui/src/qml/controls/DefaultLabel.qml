import QtQuick
import QtQuick.Controls

// The "Default: …" note at the end of a setting's row. It finds the control
// it describes, lights a dot when that control is off its default, and can
// put it back the way a user would.
Label {
    id: note
    readonly property bool isDefaultLabel: true
    // The control described. Left empty, it is the item just before this one.
    property Item control: null
    // For a row of several combo boxes, whose defaults are joined with "+".
    property list<Item> controls
    // A slider is only judged against a number given here.
    property var defaultValue: undefined
    // Resetting this one restarts the app, so it goes last.
    property bool restarts: false

    property Item sibling: null
    readonly property Item target: control || sibling
    // What stands after the colon, without case or a "(Default)" marker.
    readonly property string defaultText: {
        const at = text.indexOf(":");
        return normalized(at >= 0 ? text.slice(at + 1) : text);
    }
    readonly property var defaultParts: defaultText.split("+").map(part => part.trim())

    // "combo", "switch", "slider", or "" for what can't be judged.
    function kindOf(item) {
        if (!item)
            return "";
        if (item.currentText !== undefined && item.textAt !== undefined)
            return "combo";
        if (item.checkable !== undefined && item.toggle !== undefined)
            return item.checkable ? "switch" : "";
        if (item.stepSize !== undefined && item.increase !== undefined)
            return defaultValue !== undefined ? "slider" : "";
        return "";
    }
    function normalized(text) {
        return String(text).trim().toLowerCase().replace(/\s*\(default\)$/, "");
    }
    function comboIndex(combo, wanted) {
        for (let i = 0; i < combo.count; ++i)
            if (normalized(combo.textAt(i)) === wanted)
                return i;
        return -1;
    }
    function wantedFor(i) {
        return i < defaultParts.length ? defaultParts[i] : normalized(controls[i].textAt(0));
    }
    function sliderOff(slider) {
        return Math.abs(slider.value - defaultValue) > Math.max(slider.stepSize / 2, 0.0001);
    }

    readonly property string kind: controls.length > 0 ? "combos" : kindOf(target)
    readonly property bool judged: {
        switch (kind) {
        case "combos":
            for (let i = 0; i < controls.length; ++i)
                if (kindOf(controls[i]) !== "combo" || comboIndex(controls[i], wantedFor(i)) < 0)
                    return false;
            return true;
        case "combo":
            // Depends on the model, which may arrive late.
            return target.count > 0 && comboIndex(target, defaultText) >= 0;
        case "switch":
            return ["on", "off", "yes", "no"].includes(defaultText);
        case "slider":
            return true;
        }
        return false;
    }
    readonly property bool changed: {
        if (!judged)
            return false;
        switch (kind) {
        case "combos":
            for (let i = 0; i < controls.length; ++i)
                if (normalized(controls[i].currentText) !== wantedFor(i))
                    return true;
            return false;
        case "combo":
            return normalized(target.currentText) !== defaultText;
        case "switch":
            return target.checked !== (defaultText === "on" || defaultText === "yes");
        case "slider":
            return sliderOff(target);
        }
        return false;
    }

    function resetCombo(combo, wanted) {
        const index = comboIndex(combo, wanted);
        if (index < 0 || normalized(combo.currentText) === wanted)
            return;
        // The control's own handler writes the setting, and its binding
        // follows; only a combo without one is moved by hand.
        combo.activated(index);
        if (combo.currentIndex !== index)
            combo.currentIndex = index;
    }
    // Puts the control back by driving it as a user would, so that its
    // handlers store the value.
    function reset() {
        if (!changed)
            return;
        switch (kind) {
        case "combos":
            for (let i = 0; i < controls.length; ++i)
                resetCombo(controls[i], wantedFor(i));
            break;
        case "combo":
            resetCombo(target, defaultText);
            break;
        case "switch":
            target.toggle();
            target.toggled();
            target.clicked();
            break;
        case "slider":
            // Stepped rather than assigned, which would cut the slider's
            // value loose from its setting.
            for (let guard = 0; guard < 5000 && sliderOff(target); ++guard) {
                const before = target.value;
                if (before > defaultValue)
                    target.decrease();
                else
                    target.increase();
                if (target.value === before)
                    break;
            }
            target.moved();
            break;
        }
    }

    function findSibling() {
        if (!parent)
            return null;
        const items = parent.children;
        for (let i = 1; i < items.length; ++i)
            if (items[i] === note)
                return items[i - 1];
        return null;
    }
    Component.onCompleted: sibling = findSibling()

    color: changed ? theme.foreground : theme.muted
    font.pixelSize: Math.round(14 * root.ui)
    leftPadding: Math.round(14 * root.ui)

    Behavior on color { ColorAnimation { duration: 140 } }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.round(7 * root.ui)
        height: width
        radius: width / 2
        color: theme.accent
        visible: note.changed
    }
}
