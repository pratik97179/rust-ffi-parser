import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../system/compositions/peek_sheet/peek_sheet.dart';
import '../../system/compositions/scene_view/scene_view.dart';
import '../../system/compositions/tab_strip/tab_strip.dart';
import '../../system/foundations/layout/responsive.dart';
import '../../system/foundations/motion/motion.dart';
import '../../system/foundations/tokens/tokens.dart';
import '../../system/primitives/role_text/role_text.dart';
import '../../system/primitives/surface/surface.dart';
import '../file/file_tab.dart';
import '../history/history_tab.dart';
import '../layers/layers_tab.dart';
import '../results/results_tab.dart';
import '../run/run_tab.dart';
import 'bench_model.dart';
import 'heading.dart';
import 'room.dart';

/// The whole app: one room behind, a title above, and a sheet with the content
/// of the chosen tab below.
class BenchShell extends StatefulWidget {
  const BenchShell({super.key, this.model});

  /// Given by the gallery and by tools that need to look inside.
  final BenchModel? model;

  @override
  State<BenchShell> createState() => _BenchShellState();
}

class _BenchShellState extends State<BenchShell> {
  late final BenchModel _model = widget.model ?? BenchModel();
  late final _room = Room(_model);
  double _pinchStart = 0;

  /// Where the title ends and, on a narrow screen, where the sheet begins.
  double _titleEnd = 0;
  double _sheetTop = 0;

  @override
  void initState() {
    super.initState();
    _model.addListener(_onChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rate = View.of(context).display.refreshRate;
    _room
      ..frame = 1000 / (rate > 0 ? rate : 60)
      ..scene.calm = isCalm(context)
      ..sync();
  }

  @override
  void dispose() {
    _model.removeListener(_onChange);
    if (widget.model == null) _model.dispose();
    _room.dispose();
    super.dispose();
  }

  void _onChange() {
    _room.sync();
    setState(() {});
  }

  /// Waits until every block has settled, so that nothing is drawn while the
  /// app measures.
  Future<void> _untilStill() async {
    do {
      WidgetsBinding.instance.scheduleFrame();
      await WidgetsBinding.instance.endOfFrame;
    } while (_room.scene.isMoving);
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }

  void _pinch(double amount, {required bool isStart}) {
    if (_model.tab != BenchTab.file) return;
    if (isStart) _pinchStart = _model.cursor.place;
    final place = (_pinchStart + amount * 1.2).clamp(0.0, 3.0);
    _model.moveCursor(_model.cursor.at(place));
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Tone.room.color,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return isWide(size) ? _wide(size) : _narrow(size);
      },
    ),
  );

  /// The content lies over the scene in a sheet.
  Widget _narrow(Size size) => Stack(
    children: [
      Positioned.fill(
        child: _scene(Rect.fromLTRB(0, _titleEnd, size.width, _sheetTop)),
      ),
      Positioned(top: 0, left: 0, right: 0, child: _header()),
      Positioned.fill(
        child: PeekSheet(
          page: _model.tab,
          topGap: _titleEnd,
          bottomGap: TabStrip.heightOf(context),
          onRest: (y) {
            if (y != _sheetTop) setState(() => _sheetTop = y);
          },
          child: _content(),
        ),
      ),
      Positioned(left: 0, right: 0, bottom: 0, child: _tabs()),
    ],
  );

  /// The content stands beside the scene, because the screen is not tall
  /// enough for both.
  Widget _wide(Size size) {
    final padding = MediaQuery.paddingOf(context);
    final panel = min(Extent.panel.pixels + padding.right, size.width / 2);
    final width = size.width - panel;
    return Row(
      children: [
        SizedBox(
          width: width,
          child: Stack(
            children: [
              Positioned.fill(
                child: _scene(
                  Rect.fromLTRB(
                    padding.left,
                    _titleEnd,
                    width,
                    size.height - padding.bottom,
                  ),
                ),
              ),
              Positioned(top: 0, left: 0, right: 0, child: _header()),
            ],
          ),
        ),
        Expanded(
          child: Surface(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    key: ValueKey(_model.tab),
                    padding: EdgeInsets.fromLTRB(
                      Space.edge.pixels,
                      padding.top + Space.near.pixels,
                      Space.edge.pixels + padding.right,
                      Space.edge.pixels,
                    ),
                    child: _content(),
                  ),
                ),
                _tabs(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _scene(Rect frame) {
    if (frame.height > 0 && frame.width > 0) _room.scene.fitInto(frame);
    return SceneView(
      controller: _room.scene,
      description: _describe(),
      onPicked: _room.pick,
      onFrame: _room.onFrame,
      onPinch: _pinch,
    );
  }

  Widget _tabs() => TabStrip(
    labels: [for (final tab in BenchTab.values) tab.label],
    selected: _model.tab.index,
    onSelected: (index) => _model.selectTab(BenchTab.values[index]),
  );

  Widget _header() {
    final (:title, :text) = headingOf(_model, _room.frame);
    final padding = MediaQuery.paddingOf(context);
    return IgnorePointer(
      child: Measured(
        onSize: (size) => WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _titleEnd = size.height);
        }),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            padding.left + Space.block.pixels,
            padding.top + Space.near.pixels,
            Space.block.pixels,
            Space.near.pixels,
          ),
          child: Semantics(
            liveRegion: _model.phase != RunPhase.fastReplay,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.hug.pixels,
              children: [
                Semantics(
                  header: true,
                  child: RoleText(title, role: TextRole.title),
                ),
                RoleText(text, tone: Tone.inkSoft),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _describe() => switch (_model.tab) {
    BenchTab.run => 'Three trays that fill with values, one for each strategy',
    BenchTab.results => 'A field of bars, by document size and strategy',
    BenchTab.layers => 'One run drawn as six stacked layers',
    BenchTab.file => 'The document as blocks, one group for each part',
    BenchTab.history => 'A shelf with one plate for each experiment',
  };

  Widget _content() => switch (_model.tab) {
    BenchTab.run => RunTab(
      model: _model,
      onStart: () => _model.startRun(_untilStill),
    ),
    BenchTab.results => ResultsTab(model: _model, frame: _room.frame),
    BenchTab.layers => LayersTab(model: _model, frame: _room.frame),
    BenchTab.file => FileTab(model: _model),
    BenchTab.history => HistoryTab(model: _model),
  };
}
