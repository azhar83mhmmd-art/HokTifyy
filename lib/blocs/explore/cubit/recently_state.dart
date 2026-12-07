part of 'recently_cubit.dart';

class RecentlyCubitState {
  final List<Track> tracks;

  /// Hari berturut-turut ada lagu yang diputar (untuk kartu streak Beranda).
  final int streakDays;

  /// Lagu & artis yang paling sering diputar (untuk bagian "Andalan kamu").
  final List<Track> frequentTracks;
  final List<ArtistSummary> frequentArtists;

  const RecentlyCubitState({
    required this.tracks,
    this.streakDays = 0,
    this.frequentTracks = const [],
    this.frequentArtists = const [],
  });

  RecentlyCubitState copyWith({
    List<Track>? tracks,
    int? streakDays,
    List<Track>? frequentTracks,
    List<ArtistSummary>? frequentArtists,
  }) {
    return RecentlyCubitState(
      tracks: tracks ?? this.tracks,
      streakDays: streakDays ?? this.streakDays,
      frequentTracks: frequentTracks ?? this.frequentTracks,
      frequentArtists: frequentArtists ?? this.frequentArtists,
    );
  }
}

class RecentlyCubitInitial extends RecentlyCubitState {
  const RecentlyCubitInitial() : super(tracks: const []);
}
