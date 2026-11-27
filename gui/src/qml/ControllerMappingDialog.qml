import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

import org.streetpea.chiaking

import "controls" as C

DialogView {
    id: dialog
    property bool finalClosing: false
    property bool quitButtonMapping: true
    title: Chiaki.currentControllerType
    buttonText: qsTr("Update Controller Mapping")
    buttonEnabled: Chiaki.controllerMappingAltered
    onAccepted: {
        Chiaki.controllerMappingApply();
        Chiaki.controllerMappingQuit();
    }
    Component.onDestruction: {
        if(Chiaki.controllerMappingInProgress)
        {
            finalClosing = true;
            Chiaki.controllerMappingButtonQuit();
            Chiaki.controllerMappingQuit();
        }  
    }

    Item {
        // Controller Mapping
        GridLayout {
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: Math.round(20 * root.ui)
            }
            columns: 3
            rowSpacing: Math.round(10 * root.ui)
            columnSpacing: Math.round(28 * root.ui)

        CheckBox {
            id: analogStickMapping
            spacing: Math.round(10 * root.ui)
            indicator: C.SwitchIndicator { control: analogStickMapping }
            property bool firstInFocusChain: true
            property bool lastInFocusChain: false
            text: qsTr("Allow mapping analog sticks and L2/R2")
            checked: Chiaki.enableAnalogStickMapping
            onToggled: Chiaki.enableAnalogStickMapping = checked
            Keys.onPressed: (event) => {
                switch (event.key) {
                case Qt.Key_Down:
                    if (!lastInFocusChain) {
                        let item = nextItemInFocusChain();
                        if (item)
                            item.forceActiveFocus(Qt.TabFocusReason);
                        for(var i = 0; i < 5; i++)
                        {
                            let item2 = item.nextItemInFocusChain();
                            if (item)
                            {
                                item.forceActiveFocus(Qt.TabFocusReason);
                                item = item2;
                            }
                        }
                        event.accepted = true;
                    }
                    break;
                case Qt.Key_Right:
                    if (!lastInFocusChain) {
                        let item = nextItemInFocusChain();
                        if (item)
                            item.forceActiveFocus(Qt.TabFocusReason);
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
                activeFocusOnTab: true
                id: chiakiButtons
                model: Chiaki.currentControllerMapping
                RowLayout {
                    spacing: Math.round(14 * root.ui)

                    Item {
                        Layout.preferredWidth: Math.round(70 * root.ui)
                        Layout.preferredHeight: mappingIcon.implicitHeight

                        C.PadIcon {
                            id: mappingIcon
                            anchors {
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                            }
                            name: modelData.buttonName
                        }
                    }

                    C.PlainPill {
                        property bool firstInFocusChain: false
                        property bool lastInFocusChain: false
                        Layout.preferredWidth: Math.round(150 * root.ui)
                        text: {
                            if(modelData.physicalButton.length > 0)
                                modelData.physicalButton[0]
                        }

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
                                    if (!firstInFocusChain && (((index + 1)% 3) != 0)) {
                                        let item = nextItemInFocusChain(false);
                                        if (item)
                                            item.forceActiveFocus(Qt.TabFocusReason);
                                        event.accepted = true;
                                    }
                                    break;
                                case Qt.Key_Right:
                                    if (!lastInFocusChain) {
                                        let item = nextItemInFocusChain();
                                        if (item)
                                            item.forceActiveFocus(Qt.TabFocusReason);
                                        event.accepted = true;
                                    }
                                    break;
                                case Qt.Key_Up:
                                    if (!firstInFocusChain && index > 1)
                                    {
                                        let item = nextItemInFocusChain(false);
                                        if (item)
                                            item.forceActiveFocus(Qt.TabFocusReason);
                                        let count = index == 2 ? 5 : 6;
                                        for(var i = 0; i < count; i++)
                                        {
                                            let item2 = item.nextItemInFocusChain(false);
                                            if (item)
                                            {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                item = item2;
                                            }
                                        }
                                        event.accepted = true;
                                    }
                                    break;
                                case Qt.Key_Down:
                                    if (!lastInFocusChain && index < (chiakiButtons.count - 3)) {
                                        let item = nextItemInFocusChain();
                                        if (item)
                                            item.forceActiveFocus(Qt.TabFocusReason);
                                        for(var i = 0; i < 6; i++)
                                        {
                                            let item2 = item.nextItemInFocusChain();
                                            if (item)
                                            {
                                                item.forceActiveFocus(Qt.TabFocusReason);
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
                        onClicked: {
                            buttonDialog.show({
                                value: modelData.buttonValue,
                                buttonIndex: 0,
                                mappingIndex: index,
                            });
                        }
                    }

                    C.PlainPill {
                        property bool firstInFocusChain: false
                        property bool lastInFocusChain: index == (chiakiButtons.count - 1)
                        Layout.preferredWidth: Math.round(150 * root.ui)
                        text: {
                            if(modelData.physicalButton.length > 1)
                                modelData.physicalButton[1]
                        }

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
                                case Qt.Key_Right:
                                    if  (!lastInFocusChain && ((index - 1) % 3) != 0) {
                                        let item = nextItemInFocusChain();
                                        if (item)
                                            item.forceActiveFocus(Qt.TabFocusReason);
                                        event.accepted = true;
                                    }
                                    break;
                                case Qt.Key_Up:
                                    if (!firstInFocusChain && index > 1) {
                                        let item = nextItemInFocusChain(false);
                                        if (item)
                                            item.forceActiveFocus(Qt.TabFocusReason);
                                        for(var i = 0; i < 6; i++)
                                        {
                                            let item2 = item.nextItemInFocusChain(false);
                                            if (item)
                                            {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                item = item2;
                                            }
                                        }
                                        event.accepted = true;
                                    }
                                    break;
                                case Qt.Key_Down:
                                    if (!lastInFocusChain && index < (chiakiButtons.count - 3)) {
                                        let item = nextItemInFocusChain();
                                        if (item)
                                            item.forceActiveFocus(Qt.TabFocusReason);
                                        for(var i = 0; i < 6; i++)
                                        {
                                            let item2 = item.nextItemInFocusChain();
                                            if (item)
                                            {
                                                item.forceActiveFocus(Qt.TabFocusReason);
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
                        onClicked: {
                            buttonDialog.show({
                                value: modelData.buttonValue,
                                buttonIndex: 1,
                                mappingIndex: index,
                            });
                        }
                    }
                }
            }
        }

        C.PopupPanel {
            id: buttonDialog
            property int buttonValue
            property int buttonIndex
            property int mappingIndex
            property bool resetFocus: true
            focus: false
            title: qsTr("Button Capture")
            closePolicy: Popup.CloseOnPressOutside
            onOpened: {
                Chiaki.controllerMappingSelectButton();
                buttonLabel.forceActiveFocus((Qt.TabFocusReason));
            }
            onClosed: {
                if(quitButtonMapping)
                    Chiaki.controllerMappingButtonQuit();
                else
                    quitButtonMapping = true;
                if(resetFocus)
                {
                    let item = chiakiButtons.itemAt(mappingIndex)
                    if(item)
                    {
                        let item2 = item.children[buttonIndex + 1];
                        if(item2)
                            item2.forceActiveFocus(Qt.TabFocusReason);
                    }
                }
                else
                    resetFocus = true;
                buttonLabel.focus = false;
                focus = false;
            }

            function show(opts) {
                buttonValue = opts.value;
                buttonIndex = opts.buttonIndex;
                mappingIndex = opts.mappingIndex;
                open();
            }

            Label {
                Layout.preferredWidth: Math.round(440 * root.ui)
                id: buttonLabel
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("Press the button on your %1 that should act as this one.").arg(Chiaki.currentControllerType)
            }
        }

        Connections {
            target: Chiaki

            function onControllerMappingInProgressChanged()
            {
                if(!Chiaki.controllerMappingInProgress && !finalClosing)
                    dialog.close();
            }

            function onControllerMappingButtonSelected(pressedButton, chiaki_button_value, chiaki_button_name)
            {
                Chiaki.updateButton(buttonDialog.buttonValue, pressedButton, buttonDialog.buttonIndex);
                quitButtonMapping = false;
                buttonDialog.close();
            }
        }
    }
}
