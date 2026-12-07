import 'package:flutter/services.dart';
import 'package:msgpack_dart/msgpack_dart.dart';
import 'package:rxdart/rxdart.dart';

import 'client.dart';
import 'client_android.dart';
import 'enums.dart';
import 'models.dart';

const _pluginNamespace = 'com.ghosten.player/api';

class Api {
  static late final ApiClient client;

  static Uri get baseUrl => client.baseUrl;

  static const _methodChannel = MethodChannel(_pluginNamespace);

  static Future<bool> initialized([ApiClient? apiClient]) async {
    final client = apiClient ?? await Client.initialize();
    if (client != null) {
      Api.client = client;
      return true;
    } else {
      return false;
    }
  }

  static Future<String?> databasePath() => _methodChannel.invokeMethod('databasePath');

  static Future<String?> localIpAddress() => _methodChannel.invokeMethod('localIpAddress');

  /// Data Start
  static Future<void> syncData(String filePath) {
    return client.post(.syncData, data: {'path': filePath});
  }

  static Future<void> rollbackData() {
    return client.post(.rollbackData);
  }

  static Future<void> resetData() {
    return client.post(.resetData);
  }

  /// Data End

  /// File Start
  static Future<DriverFileInfo> fileInfo(String id) async {
    final data = await client.get(.fileInfo, queryParameters: {'id': id});
    return DriverFileInfo.fromJson(data);
  }

  static Future<List<DriverFile>> fileList(
    int driverId,
    String parentFileId, {
    FileType? type,
    FileCategory? category,
  }) async {
    final data = await client.post(
      .fileList,
      data: {'driverId': driverId, 'parentFileId': parentFileId, 'type': type?.index, 'category': category?.index},
    );
    return listFromJson(data, DriverFile.fromJson);
  }

  static Future<void> fileRename(int driverId, String fileId, String newName) {
    return client.post(.fileRename, data: {'driverId': driverId, 'fileId': fileId, 'name': newName});
  }

  static Future<void> fileRemove(int driverId, String fileId) {
    return client.delete(.fileRemove, data: {'driverId': driverId, 'fileId': fileId});
  }

  static Future<void> fileMkdir(int driverId, String parentFileId, String name) {
    return client.put(.fileMkdir, data: {'driverId': driverId, 'parentFileId': parentFileId, 'name': name});
  }

  static Future<PlaybackInfo> playbackInfo(dynamic id) async {
    final data = await client.get(.playbackInfo, queryParameters: {'id': id});
    return PlaybackInfo.fromJson(data);
  }

  /// File End

  /// Player Start
  static Future<List<PlayerHistory>> playerHistory() async {
    final data = await client.get(.playerHistory);
    return listFromJson(data, PlayerHistory.fromJson);
  }

  /// Player End

  /// Subtitle Start
  static Future<List<SubtitleData>> subtitleQueryById(String id) async {
    final data = await client.get(.subtitleQueryById, queryParameters: {'id': id});
    return listFromJson(data, SubtitleData.fromJson);
  }

  static Future<void> subtitleInsert(String id, SubtitleData subtitle) {
    return client
        .put(
          .subtitleInsert,
          data: {
            'id': id,
            'label': subtitle.label,
            'url': subtitle.url?.toString(),
            'mimeType': subtitle.mimeType,
            'language': subtitle.language,
            'selected': subtitle.selected,
          },
        )
        .onSuccess((_) => EventDispatcher.add(.subtitle, .add, id));
  }

  static Future<void> subtitleDeleteById(dynamic id) {
    return client
        .delete(.subtitleDeleteById, data: {'id': id})
        .onSuccess((_) => EventDispatcher.add(.subtitle, .delete, id));
  }

  /// Subtitle End
  /// Setting Start
  static Future<SettingScraper> settingScraperQuery() async {
    final data = await client.get(.settingScraperQuery);
    return SettingScraper.fromJson(data);
  }

  static Future<void> settingScraperUpdate(SettingScraper data) {
    return client.post(.settingScraperUpdate, data: data.toJson());
  }

  /// Setting End

  /// DownloadTask Start
  static Future<void> downloadTaskCreate(dynamic id, Future<void> checkPermission) {
    return client.put(.downloadTaskCreate, data: {'id': id});
  }

  static Future<void> downloadTaskPauseById(int id) {
    return client.post(.downloadTaskPauseById, data: {'id': id});
  }

  static Future<void> downloadTaskResumeById(int id) {
    return client.post(.downloadTaskResumeById, data: {'id': id});
  }

  static Future<void> downloadTaskDeleteById(int id, {bool deleteFile = false}) {
    return client.delete(.downloadTaskDeleteById, data: {'id': id, 'deleteFile': deleteFile});
  }

  static Future<List<DownloadTask>> downloadTaskQueryByAll() async {
    final data = await client.get(.downloadTaskQueryByAll);
    return listFromJson(data, DownloadTask.fromJson);
  }

  /// DownloadTask End

  /// ScheduleTask Start
  static Future<List<ScheduleTask>> scheduleTaskQueryByAll() async {
    final data = await client.get(.scheduleTaskQueryByAll);
    return listFromJson(data, ScheduleTask.fromJson);
  }

  static Future<void> scheduleTaskPauseById(int id) {
    return client.post(.scheduleTaskPauseById, data: {'id': id});
  }

  static Future<void> scheduleTaskResumeById(int id) {
    return client.post(.scheduleTaskResumeById, data: {'id': id});
  }

  static Future<void> scheduleTaskDeleteById(int id) {
    return client.delete(.scheduleTaskDeleteById, data: {'id': id});
  }

  static Stream<ScheduleTaskEventData> scheduleTaskEvent() async* {
    var retry = 0;
    while (retry < 3) {
      yield* client
          .streamWithCallback<ScheduleTaskEventData, dynamic>(
            client.post(.scheduleTaskEvent),
            ScheduleTaskEventData.fromJson,
          )
          .doOnData((data) {
            switch (data.type) {
              case ScheduleTaskEventType.syncLibrary:
              case ScheduleTaskEventType.scrapeLibrary:
              case ScheduleTaskEventType.palette:
                if (data.subType == .done) {
                  EventDispatcher.add(.library, .update);
                }
            }
          });
      await Future.delayed(const Duration(seconds: 3));
      retry++;
    }
  }

  /// ScheduleTask End

  /// Session Start
  static Future<Session<T>> sessionStatus<T>(String id) async {
    final data = await client.get(.sessionStatus, queryParameters: {'id': id});
    return Session.fromJson(data);
  }

  static Future<SessionCreate> sessionCreate() async {
    final data = await client.put(.sessionCreate);
    final id = IdResponse.fromJson(data).id;
    final ip = await localIpAddress();

    return SessionCreate(
      id: id,
      uri: baseUrl.replace(host: ip, path: '/session/webpage', queryParameters: {'id': id.toString()}),
    );
  }

  /// Session End

  /// DNS Start
  static Future<List<DNSOverride>> dnsOverrideQueryAll() async {
    final data = await client.get(.dnsOverrideQueryAll);
    return listFromJson(data, DNSOverride.fromJson);
  }

  static Future<void> dnsOverrideInsert({required String domain, required String ip}) {
    return client
        .put(.dnsOverrideInsert, data: {'domain': domain, 'ip': ip})
        .onSuccess((_) => EventDispatcher.add(.dns, .add));
  }

  static Future<void> dnsOverrideUpdateById({required int id, required String domain, required String ip}) {
    return client
        .post(.dnsOverrideUpdateById, data: {'id': id, 'domain': domain, 'ip': ip})
        .onSuccess((_) => EventDispatcher.add(.dns, .update));
  }

  static Future<void> dnsOverrideDeleteById(int id) {
    return client.delete(.dnsOverrideDeleteById, data: {'id': id}).onSuccess((_) => EventDispatcher.add(.dns, .delete));
  }

  /// DNS End

  /// Server Start
  static Future<List<Server>> serverQueryAll() async {
    final data = await client.get(.serverQueryAll);
    return listFromJson(data, Server.fromJson);
  }

  static Future<void> serverInsert({
    required ServerType type,
    required String host,
    required String username,
    String? userPassword,
    String? userAgent,
  }) {
    return client
        .put(
          .serverInsert,
          data: {
            'type': type.index,
            'host': host.trim(),
            'username': username.trim(),
            'userPassword': userPassword?.trim(),
            'userAgent': (userAgent?.isNotEmpty ?? false) ? userAgent : null,
          },
        )
        .onSuccess((_) => EventDispatcher.add(.server, .add));
  }

  static Future<void> serverActiveById(int id) {
    return client.post(.serverActiveById, data: {'id': id}).onSuccess((_) => EventDispatcher.add(.server, .update, id));
  }

  static Future<void> serverDeleteById(int id) {
    return client
        .delete(.serverDeleteById, data: {'id': id})
        .onSuccess((_) => EventDispatcher.add(.server, .delete, id));
  }

  /// Server End

  /// Search Start
  static Future<SearchFuzzyResult> searchFuzzy([MediaSearchQuery query = const MediaSearchQuery()]) async {
    final data = await client.post(.searchFuzzy, data: query.toMap());
    return SearchFuzzyResult.fromJson(data);
  }

  /// Search End

  /// Playlist Start
  static Future<List<Playlist>> playlistQueryAll() async {
    final data = await client.get(.playlistQueryAll);
    return listFromJson(data, Playlist.fromJson);
  }

  static Future<Playlist> playlistQueryById(dynamic id) async {
    final data = await client.get(.playlistQueryById, queryParameters: {'id': id});
    return Playlist.fromJson(data);
  }

  static Future<void> playlistInsert(String url, String? title) {
    return client
        .put(.playlistInsert, data: {'url': url, 'title': title})
        .onSuccess((_) => EventDispatcher.add(.playlist, .add));
  }

  static Future<void> playlistUpdateById(int id, String url, String? title) {
    return client
        .post(.playlistUpdateById, data: {'id': id, 'url': url, 'title': title})
        .onSuccess((_) => EventDispatcher.add(.playlist, .update, id));
  }

  static Future<void> playlistDeleteById(int id) {
    return client
        .delete(.playlistDeleteById, data: {'id': id})
        .onSuccess((_) => EventDispatcher.add(.playlist, .delete, id));
  }

  static Future<void> playlistRefreshById(int id) {
    return client
        .post(.playlistRefreshById, data: {'id': id})
        .onSuccess((_) => EventDispatcher.add(.playlist, .update, id));
  }

  static Future<List<Channel>> playlistChannelsQueryById(int id) async {
    final data = await client.get(.playlistChannelsQueryById, queryParameters: {'id': id});
    return listFromJson(data, Channel.fromJson);
  }

  static Future<List<ChannelEpgItem>> epgQueryByChannelId(int id) async {
    final data = await client.get(.epgQueryByChannelId, queryParameters: {'id': id});
    return listFromJson(data, ChannelEpgItem.fromJson);
  }

  /// Playlist End

  /// Storage Start
  static Future<List<Storage>> storageQueryAll() async {
    final data = await client.get(.storageQueryAll);
    return listFromJson(data, Storage.fromJson);
  }

  static Stream<dynamic> storageInsert(DriverType type, dynamic data) {
    return client
        .streamWithCallback<dynamic, dynamic>(
          client.put(.storageInsert, data: {'type': type.index, 'data': data}),
          (data) => data,
        )
        .doOnDone(() => EventDispatcher.add(.storage, .add));
  }

  static Future<List<dynamic>> storageSettingQueryById(int id) {
    return client
        .get(.storageSettingQueryById, queryParameters: {'id': id})
        .then((data) => deserialize(Uint8List.fromList((data as List).cast<int>())));
  }

  static Future<void> storageSettingUpdateById(int id, List<dynamic> settings) {
    return client.post(.storageSettingUpdateById, data: {'id': id, 'settings': settings});
  }

  static Future<void> storageDeleteById(int id) {
    return client
        .delete(.storageDeleteById, data: {'id': id})
        .onSuccess((_) => EventDispatcher.add(.storage, .delete, id));
  }

  /// Storage End

  /// Movie Start
  static Future<List<MediaRecommendation>> movieRecommendation() async {
    final data = await client.get(.movieRecommendation);
    return listFromJson(data, MediaRecommendation.fromJson);
  }

  static Future<PageData<Movie>> movieQueryAll([MediaSearchQuery? query]) async {
    final data = await client.post(.movieQueryAll, data: query?.toMap());
    return PageData.fromJson(data, Movie.fromJson);
  }

  static Future<Movie> movieQueryById(dynamic id) async {
    final data = await client.get(.movieQueryById, queryParameters: {'id': id});
    return Movie.fromJson(data);
  }

  static Future<List<Movie>> movieNextToPlayQueryAll() async {
    final data = await client.get(.movieNextToPlayQueryAll);
    return listFromJson(data, Movie.fromJson);
  }

  static Future<void> movieMetadataUpdateById(Map<String, dynamic> data) {
    return client
        .post(.movieMetadataUpdateById, data: data)
        .onSuccess((_) => EventDispatcher.add(.movie, .update, data['id']));
  }

  static Future<void> movieScraperById(
    dynamic id,
    String scraperId,
    ScraperType scraperType,
    SupportedLanguages? scraperLang,
  ) {
    return client
        .post(
          .movieScraperById,
          data: {'id': id, 'scraperType': scraperType.index, 'scraperId': scraperId, 'scraperLang': scraperLang?.index},
        )
        .onSuccess((_) => EventDispatcher.add(.movie, .update, id));
  }

  static Future<List<SearchResult>> movieScraperSearch(
    dynamic id,
    String title, {
    SupportedLanguages? language,
    int? year,
  }) async {
    final data = await client.get(
      .movieScraperSearch,
      queryParameters: {'id': id, 'title': title, 'year': year, 'language': language?.index},
    );
    return listFromJson(data, SearchResult.fromJson);
  }

  static Future<void> movieRenameById(dynamic id) {
    return client.post(.movieRenameById, data: {'id': id});
  }

  static Future<void> movieDeleteById(dynamic id) {
    return client.delete(.movieDeleteById, data: {'id': id}).onSuccess((_) => EventDispatcher.add(.movie, .delete, id));
  }

  /// Movie End

  /// TV Start
  static Future<List<MediaRecommendation>> tvRecommendation() async {
    final data = await client.get(.tvRecommendation);
    return listFromJson(data, MediaRecommendation.fromJson);
  }

  /// TV Series Start
  static Future<PageData<TVSeries>> tvSeriesQueryAll([MediaSearchQuery? query]) async {
    final data = await client.post(.tvSeriesQueryAll, data: query?.toMap());
    return PageData.fromJson(data, TVSeries.fromJson);
  }

  static Future<TVSeries> tvSeriesQueryById(dynamic id) async {
    final data = await client.get(.tvSeriesQueryById, queryParameters: {'id': id});
    return TVSeries.fromJson(data);
  }

  static Future<List<TVEpisode>> tvSeriesNextToPlayQueryAll() async {
    final data = await client.get(.tvSeriesNextToPlayQueryAll);
    return listFromJson(data, TVEpisode.fromJson);
  }

  static Future<void> tvSeriesScraperById(
    dynamic id,
    String scraperId,
    ScraperType scraperType,
    SupportedLanguages? language,
  ) {
    return client
        .post(
          .tvSeriesScraperById,
          data: {'id': id, 'scraperType': scraperType.index, 'scraperId': scraperId, 'scraperLang': language?.index},
        )
        .onSuccess((_) => EventDispatcher.add(.series, .update, id));
  }

  static Future<List<SearchResult>> tvSeriesScraperSearch(
    dynamic id,
    String title, {
    SupportedLanguages? language,
    int? year,
  }) async {
    final data = await client.get(
      .tvSeriesScraperSearch,
      queryParameters: {'id': id, 'title': title, 'year': year, 'language': language?.index},
    );
    return listFromJson(data, SearchResult.fromJson);
  }

  static Future<void> tvSeriesSyncById(dynamic id, [SupportedLanguages? language]) {
    return client
        .post(.tvSeriesSyncById, data: {'id': id, 'language': language?.index})
        .onSuccess((_) => EventDispatcher.add(.series, .update, id));
  }

  static Future<void> tvSeriesMetadataUpdateById(Map<String, dynamic> data) {
    return client
        .post(.tvSeriesMetadataUpdateById, data: data)
        .onSuccess((_) => EventDispatcher.add(.series, .update, data['id']));
  }

  static Future<void> tvSeriesRenameById(dynamic id) {
    return client.post(.tvSeriesRenameById, data: {'id': id});
  }

  static Future<void> tvSeriesDeleteById(dynamic id) {
    return client
        .delete(.tvSeriesDeleteById, data: {'id': id})
        .onSuccess((_) => EventDispatcher.add(.series, .delete, id));
  }

  /// TV Series End

  /// TV Season Start
  static Future<TVSeason> tvSeasonQueryById(dynamic id) async {
    final data = await client.get(.tvSeasonQueryById, queryParameters: {'id': id});
    return TVSeason.fromJson(data);
  }

  static Future<dynamic> tvSeasonNumberUpdate(TVSeason season, int seasonNum) {
    return client
        .post(.tvSeasonNumberUpdate, data: {'id': season.id, 'season': seasonNum})
        .then((data) => IdResponse.fromJson(data).id)
        .onSuccess((id) => EventDispatcher.add(.season, season.id ? .update : .delete, season.id));
  }

  static Future<void> tvSeasonDeleteById(dynamic id) {
    return client
        .delete(.tvSeasonDeleteById, data: {'id': id})
        .onSuccess((_) => EventDispatcher.add(.season, .delete, id));
  }

  /// TV Season End

  /// TV Episode Start
  static Future<PageData<TVEpisode>> tvEpisodeQueryAll([MediaSearchQuery? query]) async {
    final data = await client.post(.tvEpisodeQueryAll, data: query?.toMap());
    return PageData.fromJson(data, TVEpisode.fromJson);
  }

  static Future<TVEpisode> tvEpisodeQueryById(dynamic id) async {
    final data = await client.get(.tvEpisodeQueryById, queryParameters: {'id': id});
    return TVEpisode.fromJson(data);
  }

  static Future<void> tvEpisodeMetadataUpdateById(Map<String, dynamic> data) {
    return client
        .post(.tvEpisodeMetadataUpdateById, data: data)
        .onSuccess((_) => EventDispatcher.add(.episode, .update, data['id']));
  }

  static Future<void> tvEpisodeDeleteById(dynamic id) {
    return client
        .delete(.tvEpisodeDeleteById, data: {'id': id})
        .onSuccess((_) => EventDispatcher.add(.episode, .delete, id));
  }

  /// TV Episode End
  /// TV End

  /// Library Start
  static Future<List<Library>> libraryQueryAll(LibraryType type) async {
    final data = await client.get(.libraryQueryAll, queryParameters: {'type': type.index});
    return listFromJson(data, Library.fromJson);
  }

  static Future<dynamic> libraryInsert({
    required LibraryType type,
    required int driverId,
    required String id,
    required String parentId,
    required String filename,
  }) {
    return client
        .put(.libraryInsert, data: {'type': type.index, 'driverId': driverId, 'id': id})
        .then((data) => IdResponse.fromJson(data).id)
        .onSuccess((_) => EventDispatcher.add(.library, .add));
  }

  static Future<void> libraryRefreshById(dynamic id, SupportedLanguages language) {
    return client.post(.libraryRefreshById, data: {'id': id, 'language': language.index});
  }

  static Future<void> libraryDeleteById(dynamic id) {
    return client
        .delete(.libraryDeleteById, data: {'id': id})
        .onSuccess((_) => EventDispatcher.add(.library, .delete, id));
  }

  static Future<void> libraryEnableById(dynamic id) {
    return client
        .post(.libraryEnableById, data: {'id': id})
        .onSuccess((_) => EventDispatcher.add(.library, .update, id));
  }

  static Future<void> libraryDisableById(dynamic id) {
    return client
        .post(.libraryDisableById, data: {'id': id})
        .onSuccess((_) => EventDispatcher.add(.library, .update, id));
  }

  /// Library End

  /// Miscellaneous Start
  static Future<List<Genre>> genreQueryAll() async {
    final data = await client.get(.genreQueryAll);
    return listFromJson(data, Genre.fromJson);
  }

  static Future<List<Studio>> studioQueryAll() async {
    final data = await client.get(.studioQueryAll);
    return listFromJson(data, Studio.fromJson);
  }

  static Future<List<Keyword>> keywordQueryAll() async {
    final data = await client.get(.keywordQueryAll);
    return listFromJson(data, Keyword.fromJson);
  }

  static Future<PageData<MediaCast>> castQueryAll([SearchQuery? query]) async {
    final data = await client.get(.castQueryAll, queryParameters: query?.toMap());
    return PageData.fromJson(data, MediaCast.fromJson);
  }

  static Future<PageData<MediaCrew>> crewQueryAll([SearchQuery? query]) async {
    final data = await client.get(.crewQueryAll, queryParameters: query?.toMap());
    return PageData.fromJson(data, MediaCrew.fromJson);
  }

  static Future<void> markWatched(MediaType type, dynamic id, bool watched) {
    return client
        .post(.markWatched, data: {'id': id, 'marked': watched, 'type': type.index})
        .onSuccess(
          (_) => EventDispatcher.add(
            switch (type) {
              MediaType.movie => .movie,
              MediaType.series => .series,
              MediaType.season => .season,
              MediaType.episode => .episode,
            },
            .update,
            id,
          ),
        );
  }

  static Future<void> markFavorite(MediaType type, dynamic id, bool favorite) {
    return client
        .post(.markFavorite, data: {'id': id, 'marked': favorite, 'type': type.index})
        .onSuccess(
          (_) => EventDispatcher.add(
            switch (type) {
              MediaType.movie => .movie,
              MediaType.series => .series,
              MediaType.season => .season,
              MediaType.episode => .episode,
            },
            .update,
            id,
          ),
        );
  }

  static Future<void> updatePlayedStatus(
    LibraryType type,
    dynamic id, {
    required Duration position,
    required Duration duration,
    required PlayedStatusUpdateEventType eventType,
    dynamic others,
  }) {
    return client.post(
      .updatePlayedStatus,
      data: {
        'type': type.index,
        'eventType': eventType.index,
        'id': id,
        'position': position.inMilliseconds,
        'duration': duration.inMilliseconds,
        'others': others,
      },
    );
  }

  static Future<void> setSkipTime(SkipTimeType type, MediaType mediaType, dynamic id, Duration time) {
    return client.post(
      .setSkipTime,
      data: {'type': type.index, 'mediaType': mediaType.index, 'id': id, 'time': time.inMilliseconds},
    );
  }

  static Stream<NetworkDiagnostics> networkDiagnostics() {
    return client.streamWithCallback<NetworkDiagnostics, dynamic>(
      client.post(.networkDiagnostics),
      (data) => NetworkDiagnostics.fromJson(data),
    );
  }

  static Future<void> setTmdbApiKey(String key) {
    return client.post(.setTmdbApiKey, data: {'apiKey': key});
  }

  /// Miscellaneous End

  /// DLNA Start
  static Stream<List<dynamic>> dlnaDiscover() {
    return client.streamWithCallback<List<dynamic>, List<dynamic>>(client.post(.dlnaDiscover), (data) => data);
  }

  static Future<void> dlnaSetUri(String id, Uri uri, String playType, {String? title}) {
    return client.post(.dlnaSetUri, data: {'id': id, 'uri': uri.toString(), 'title': title, 'playType': playType});
  }

  static Future<void> dlnaPlay(String id) {
    return client.post(.dlnaPlay, data: {'id': id});
  }

  static Future<void> dlnaPause(String id) {
    return client.post(.dlnaPause, data: {'id': id});
  }

  static Future<void> dlnaStop(String id) {
    return client.post(.dlnaStop, data: {'id': id});
  }

  static Future<void> dlnaSeek(String id, Duration seek) {
    return client.post(.dlnaSeek, data: {'id': id, 'seek': seek.inSeconds});
  }

  static Future<dynamic> dlnaGetPositionInfo(String id) {
    return client.post(.dlnaGetPositionInfo, data: {'id': id});
  }

  static Future<dynamic> dlnaGetCurrentTransportActions(String id) {
    return client.post(.dlnaGetCurrentTransportActions, data: {'id': id});
  }

  static Future<dynamic> dlnaGetMediaInfo(String id) {
    return client.post(.dlnaGetMediaInfo, data: {'id': id});
  }

  static Future<dynamic> dlnaGetTransportInfo(String id) {
    return client.post(.dlnaGetTransportInfo, data: {'id': id});
  }

  static Future<void> dlnaNext(String id) {
    return client.post(.dlnaNext, data: {'id': id});
  }

  static Future<void> dlnaPrevious(String id) {
    return client.post(.dlnaPrevious, data: {'id': id});
  }

  static Future<void> dlnaSetPlayMode(String id, String playMode) {
    return client.post(.dlnaSetPlayMode, data: {'id': id, 'mode': playMode});
  }

  static Future<dynamic> dlnaGetDeviceCapabilities(String id) {
    return client.post(.dlnaGetDeviceCapabilities, data: {'id': id});
  }

  static Future<void> dlnaSetMute(String id, bool mute) {
    return client.post(.dlnaSetMute, data: {'id': id, 'mute': mute});
  }

  static Future<dynamic> dlnaGetMute(String id) {
    return client.post(.dlnaGetMute, data: {'id': id});
  }

  static Future<void> dlnaSetVolume(String id, double volume) {
    return client.post(.dlnaSetVolume, data: {'id': id, 'volume': volume});
  }

  static Future<double> dlnaGetVolume(String id) {
    return client.post(.dlnaGetVolume, data: {'id': id}).then((data) => data!);
  }

  ///  DLNA End
}

extension FutureX<T> on Future<T> {
  Future<T> onSuccess(void Function(T value) action) {
    return then((value) {
      action(value);
      return value;
    });
  }

  Future<T> onError(void Function(Object error, StackTrace st) action) {
    return catchError((Object e, StackTrace st) {
      action(e, st);
      throw Exception(e);
    });
  }
}
