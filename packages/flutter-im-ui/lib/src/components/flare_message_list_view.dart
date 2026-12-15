part of 'flare_message_list.dart';

extension _FlareMessageListView on _FlareMessageListState {
  Widget _buildView(BuildContext context) {
    final colors = FlareColors.of(context);
    _indexTimeline();
    // The rows a host handle answers for are this build's rows.
    _handle._attach(this, _locatable);
    _measureBottomAfterFrame();
    final newBelow = _newBelow;
    final latest = flareMessageListLatestEntry(
      hasNewer: widget.hasNewer,
      handled: widget.onJumpToLatest != null,
      belowCount: newBelow,
    );
    return FlareLocateHighlightScope(
      messageId: _locatedId,
      elapsedMs: _locateElapsed,
      reduceMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
      child: FlareMediaScope(
        controller: _media,
        downloadStates: _downloadStates,
        pressPicture: (id, index) =>
            _pressedPicture = index == null ? null : (id: id, index: index),
        child: FlareImageGalleryScope(
          items: _gallery(),
          retryImage: widget.onRetryImage,
          download: widget.onMediaDownload == null
              ? null
              : _downloadGalleryPicture,
          reveal: widget.onMediaReveal == null ? null : _revealGalleryPicture,
          downloadStateOf: _galleryPictureState,
          // The chat canvas the four kits share (`message.canvas`, Vue
          // `--flare-component-chat-window-bg`): the white incoming bubble is
          // drawn by its fill against this grey.
          child: ColoredBox(
            color: colors.messageCanvas,
            child: widget.messages.isEmpty
                ? Center(child: _emptyWindow())
                : Stack(
                    children: [
                      Positioned.fill(
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth:
                                  FlareSizes.messageTimelineContentMaxWidth,
                            ),
                            child: NotificationListener<Notification>(
                              onNotification: (n) {
                                // Content that grew or shrank without a
                                // scroll moves the end of the timeline.
                                if (n is ScrollMetricsNotification) {
                                  if (n.depth == 0) {
                                    _measureBottom(n.metrics);
                                    _fill(n.metrics);
                                  }
                                  return false;
                                }
                                if (n is! ScrollNotification || n.depth != 0)
                                  return false;
                                // The reader's own drag: the place is
                                // theirs again, not the located row's.
                                if (n is ScrollStartNotification &&
                                    n.dragDetails != null) {
                                  _locatedHoldId = null;
                                  _pagingHeld = false;
                                }
                                // The reader scrolling the list (a drag or
                                // a wheel) ends a hold on the answer.
                                if (n is UserScrollNotification &&
                                    n.direction != ScrollDirection.idle) {
                                  _pagingHeld = false;
                                  _tellBottom(_bottom.readerMoved());
                                }
                                if (n is ScrollUpdateNotification) {
                                  if (n.scrollDelta != 0) _cancelMenu();
                                  if (n.dragDetails != null)
                                    _askForPages(n.metrics);
                                  _syncFollow(n.metrics);
                                  _measureBottom(n.metrics);
                                } else if (n is ScrollEndNotification) {
                                  _syncFollow(n.metrics);
                                  _measureBottom(n.metrics);
                                }
                                return false;
                              },
                              child: _menuGestures(_timelineScrollView(colors)),
                            ),
                          ),
                        ),
                      ),
                      if (latest.shown)
                        PositionedDirectional(
                          end: FlareSizes.spacingMd,
                          bottom: FlareSizes.spacingMd,
                          child: FlareScrollToLatest(
                            count: latest.count,
                            onTap: () => _onLatestKey(latest.action),
                          ),
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
