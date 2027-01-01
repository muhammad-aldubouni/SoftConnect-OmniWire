// Written by OmniWire from the folders beside this file. Do not edit.
import 'package:state_shell/material.dart';
import '../mqtt/broker_connection.dart';
import '../screen.dart';
import 'button/control.dart' as c_button;
import 'choice/control.dart' as c_choice;
import 'hold/control.dart' as c_hold;
import 'slider/control.dart' as c_slider;
import 'stepper/control.dart' as c_stepper;
import 'switch/control.dart' as c_switch;

/// Each kind of control and the widget that draws it.
final Map<String, Widget Function(Control, BrokerConnection)> controlViews = {
  'button': c_button.ControlView.new,
  'choice': c_choice.ControlView.new,
  'hold': c_hold.ControlView.new,
  'slider': c_slider.ControlView.new,
  'stepper': c_stepper.ControlView.new,
  'switch': c_switch.ControlView.new,
};
