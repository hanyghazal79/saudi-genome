import 'package:flutter/material.dart';



class ResponsiveLayout extends StatelessWidget {
  final Widget mobile;
  final Widget tablet;
  final Widget desktop;
  const ResponsiveLayout({super.key, required this.mobile, required this.tablet, required this.desktop});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width < 600) {
          return MobileLayout(widget: mobile);
        } else if (width < 1200) {
          return TabletLayout(widget: tablet);
        } else {
          return DesktopLayout(widget: desktop);
        }
      },
    );
  }
}

class MobileLayout extends StatelessWidget {
  final Widget widget;
  const MobileLayout({super.key, required this.widget});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: widget,
    );
  }
}

class TabletLayout extends StatelessWidget {
  final Widget widget;
  const TabletLayout({super.key, required this.widget});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: widget,
    );
  }
}

class DesktopLayout extends StatelessWidget {
  final Widget widget;
  const DesktopLayout({super.key, required this.widget});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: widget,
    );
  }
}

