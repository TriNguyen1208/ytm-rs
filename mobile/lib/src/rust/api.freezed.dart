// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'api.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ResolvedLinkDto {
  String get id;

  /// Create a copy of ResolvedLinkDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @pragma('vm:prefer-inline')
  $ResolvedLinkDtoCopyWith<ResolvedLinkDto> get copyWith =>
      _$ResolvedLinkDtoCopyWithImpl<ResolvedLinkDto>(
          this as ResolvedLinkDto, _$identity);

  @override
  bool operator ==(Object other) {
    final _this = this as ResolvedLinkDto;
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is ResolvedLinkDto &&
            (identical(other.id, _this.id) || other.id == _this.id));
  }

  @override
  int get hashCode {
    final _this = this as ResolvedLinkDto;
    return Object.hash(runtimeType, _this.id);
  }

  @override
  String toString() {
    final _this = this as ResolvedLinkDto;
    return 'ResolvedLinkDto(id: ${_this.id})';
  }
}

/// @nodoc
abstract mixin class $ResolvedLinkDtoCopyWith<$Res> {
  factory $ResolvedLinkDtoCopyWith(
          ResolvedLinkDto value, $Res Function(ResolvedLinkDto) _then) =
      _$ResolvedLinkDtoCopyWithImpl;
  @useResult
  $Res call({String id});
}

/// @nodoc
class _$ResolvedLinkDtoCopyWithImpl<$Res>
    implements $ResolvedLinkDtoCopyWith<$Res> {
  _$ResolvedLinkDtoCopyWithImpl(this._self, this._then);

  final ResolvedLinkDto _self;
  final $Res Function(ResolvedLinkDto) _then;

  /// Create a copy of ResolvedLinkDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
  }) {
    return _then(_self.copyWith(
      id: null == id
          ? _self.id
          : id // ignore: cast_nullable_to_non_nullable
              as String,
    ));
  }
}

/// Adds pattern-matching-related methods to [ResolvedLinkDto].
extension ResolvedLinkDtoPatterns on ResolvedLinkDto {
  /// A variant of `map` that fallback to returning `orElse`.
  ///
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case final Subclass value:
  ///     return ...;
  ///   case _:
  ///     return orElse();
  /// }
  /// ```

  @optionalTypeArgs
  TResult maybeMap<TResult extends Object?>({
    TResult Function(ResolvedLinkDto_Song value)? song,
    TResult Function(ResolvedLinkDto_Album value)? album,
    TResult Function(ResolvedLinkDto_Playlist value)? playlist,
    TResult Function(ResolvedLinkDto_Artist value)? artist,
    required TResult orElse(),
  }) {
    final _that = this;
    switch (_that) {
      case ResolvedLinkDto_Song() when song != null:
        return song(_that);
      case ResolvedLinkDto_Album() when album != null:
        return album(_that);
      case ResolvedLinkDto_Playlist() when playlist != null:
        return playlist(_that);
      case ResolvedLinkDto_Artist() when artist != null:
        return artist(_that);
      case _:
        return orElse();
    }
  }

  /// A `switch`-like method, using callbacks.
  ///
  /// Callbacks receives the raw object, upcasted.
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case final Subclass value:
  ///     return ...;
  ///   case final Subclass2 value:
  ///     return ...;
  /// }
  /// ```

  @optionalTypeArgs
  TResult map<TResult extends Object?>({
    required TResult Function(ResolvedLinkDto_Song value) song,
    required TResult Function(ResolvedLinkDto_Album value) album,
    required TResult Function(ResolvedLinkDto_Playlist value) playlist,
    required TResult Function(ResolvedLinkDto_Artist value) artist,
  }) {
    final _that = this;
    switch (_that) {
      case ResolvedLinkDto_Song():
        return song(_that);
      case ResolvedLinkDto_Album():
        return album(_that);
      case ResolvedLinkDto_Playlist():
        return playlist(_that);
      case ResolvedLinkDto_Artist():
        return artist(_that);
    }
  }

  /// A variant of `map` that fallback to returning `null`.
  ///
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case final Subclass value:
  ///     return ...;
  ///   case _:
  ///     return null;
  /// }
  /// ```

  @optionalTypeArgs
  TResult? mapOrNull<TResult extends Object?>({
    TResult? Function(ResolvedLinkDto_Song value)? song,
    TResult? Function(ResolvedLinkDto_Album value)? album,
    TResult? Function(ResolvedLinkDto_Playlist value)? playlist,
    TResult? Function(ResolvedLinkDto_Artist value)? artist,
  }) {
    final _that = this;
    switch (_that) {
      case ResolvedLinkDto_Song() when song != null:
        return song(_that);
      case ResolvedLinkDto_Album() when album != null:
        return album(_that);
      case ResolvedLinkDto_Playlist() when playlist != null:
        return playlist(_that);
      case ResolvedLinkDto_Artist() when artist != null:
        return artist(_that);
      case _:
        return null;
    }
  }

  /// A variant of `when` that fallback to an `orElse` callback.
  ///
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case Subclass(:final field):
  ///     return ...;
  ///   case _:
  ///     return orElse();
  /// }
  /// ```

  @optionalTypeArgs
  TResult maybeWhen<TResult extends Object?>({
    TResult Function(String id, String? list)? song,
    TResult Function(String id)? album,
    TResult Function(String id)? playlist,
    TResult Function(String id)? artist,
    required TResult orElse(),
  }) {
    final _that = this;
    switch (_that) {
      case ResolvedLinkDto_Song() when song != null:
        return song(_that.id, _that.list);
      case ResolvedLinkDto_Album() when album != null:
        return album(_that.id);
      case ResolvedLinkDto_Playlist() when playlist != null:
        return playlist(_that.id);
      case ResolvedLinkDto_Artist() when artist != null:
        return artist(_that.id);
      case _:
        return orElse();
    }
  }

  /// A `switch`-like method, using callbacks.
  ///
  /// As opposed to `map`, this offers destructuring.
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case Subclass(:final field):
  ///     return ...;
  ///   case Subclass2(:final field2):
  ///     return ...;
  /// }
  /// ```

  @optionalTypeArgs
  TResult when<TResult extends Object?>({
    required TResult Function(String id, String? list) song,
    required TResult Function(String id) album,
    required TResult Function(String id) playlist,
    required TResult Function(String id) artist,
  }) {
    final _that = this;
    switch (_that) {
      case ResolvedLinkDto_Song():
        return song(_that.id, _that.list);
      case ResolvedLinkDto_Album():
        return album(_that.id);
      case ResolvedLinkDto_Playlist():
        return playlist(_that.id);
      case ResolvedLinkDto_Artist():
        return artist(_that.id);
    }
  }

  /// A variant of `when` that fallback to returning `null`
  ///
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case Subclass(:final field):
  ///     return ...;
  ///   case _:
  ///     return null;
  /// }
  /// ```

  @optionalTypeArgs
  TResult? whenOrNull<TResult extends Object?>({
    TResult? Function(String id, String? list)? song,
    TResult? Function(String id)? album,
    TResult? Function(String id)? playlist,
    TResult? Function(String id)? artist,
  }) {
    final _that = this;
    switch (_that) {
      case ResolvedLinkDto_Song() when song != null:
        return song(_that.id, _that.list);
      case ResolvedLinkDto_Album() when album != null:
        return album(_that.id);
      case ResolvedLinkDto_Playlist() when playlist != null:
        return playlist(_that.id);
      case ResolvedLinkDto_Artist() when artist != null:
        return artist(_that.id);
      case _:
        return null;
    }
  }
}

/// @nodoc

class ResolvedLinkDto_Song extends ResolvedLinkDto {
  const ResolvedLinkDto_Song({required this.id, this.list}) : super._();

  @override
  final String id;
  final String? list;

  /// Create a copy of ResolvedLinkDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  @pragma('vm:prefer-inline')
  $ResolvedLinkDto_SongCopyWith<ResolvedLinkDto_Song> get copyWith =>
      _$ResolvedLinkDto_SongCopyWithImpl<ResolvedLinkDto_Song>(
          this, _$identity);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is ResolvedLinkDto_Song &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.list, list) || other.list == list));
  }

  @override
  int get hashCode {
    return Object.hash(runtimeType, id, list);
  }

  @override
  String toString() {
    return 'ResolvedLinkDto.song(id: $id, list: $list)';
  }
}

/// @nodoc
abstract mixin class $ResolvedLinkDto_SongCopyWith<$Res>
    implements $ResolvedLinkDtoCopyWith<$Res> {
  factory $ResolvedLinkDto_SongCopyWith(ResolvedLinkDto_Song value,
          $Res Function(ResolvedLinkDto_Song) _then) =
      _$ResolvedLinkDto_SongCopyWithImpl;
  @override
  @useResult
  $Res call({String id, String? list});
}

/// @nodoc
class _$ResolvedLinkDto_SongCopyWithImpl<$Res>
    implements $ResolvedLinkDto_SongCopyWith<$Res> {
  _$ResolvedLinkDto_SongCopyWithImpl(this._self, this._then);

  final ResolvedLinkDto_Song _self;
  final $Res Function(ResolvedLinkDto_Song) _then;

  /// Create a copy of ResolvedLinkDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $Res call({
    Object? id = null,
    Object? list = freezed,
  }) {
    return _then(ResolvedLinkDto_Song(
      id: null == id
          ? _self.id
          : id // ignore: cast_nullable_to_non_nullable
              as String,
      list: freezed == list
          ? _self.list
          : list // ignore: cast_nullable_to_non_nullable
              as String?,
    ));
  }
}

/// @nodoc

class ResolvedLinkDto_Album extends ResolvedLinkDto {
  const ResolvedLinkDto_Album({required this.id}) : super._();

  @override
  final String id;

  /// Create a copy of ResolvedLinkDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  @pragma('vm:prefer-inline')
  $ResolvedLinkDto_AlbumCopyWith<ResolvedLinkDto_Album> get copyWith =>
      _$ResolvedLinkDto_AlbumCopyWithImpl<ResolvedLinkDto_Album>(
          this, _$identity);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is ResolvedLinkDto_Album &&
            (identical(other.id, id) || other.id == id));
  }

  @override
  int get hashCode {
    return Object.hash(runtimeType, id);
  }

  @override
  String toString() {
    return 'ResolvedLinkDto.album(id: $id)';
  }
}

/// @nodoc
abstract mixin class $ResolvedLinkDto_AlbumCopyWith<$Res>
    implements $ResolvedLinkDtoCopyWith<$Res> {
  factory $ResolvedLinkDto_AlbumCopyWith(ResolvedLinkDto_Album value,
          $Res Function(ResolvedLinkDto_Album) _then) =
      _$ResolvedLinkDto_AlbumCopyWithImpl;
  @override
  @useResult
  $Res call({String id});
}

/// @nodoc
class _$ResolvedLinkDto_AlbumCopyWithImpl<$Res>
    implements $ResolvedLinkDto_AlbumCopyWith<$Res> {
  _$ResolvedLinkDto_AlbumCopyWithImpl(this._self, this._then);

  final ResolvedLinkDto_Album _self;
  final $Res Function(ResolvedLinkDto_Album) _then;

  /// Create a copy of ResolvedLinkDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $Res call({
    Object? id = null,
  }) {
    return _then(ResolvedLinkDto_Album(
      id: null == id
          ? _self.id
          : id // ignore: cast_nullable_to_non_nullable
              as String,
    ));
  }
}

/// @nodoc

class ResolvedLinkDto_Playlist extends ResolvedLinkDto {
  const ResolvedLinkDto_Playlist({required this.id}) : super._();

  @override
  final String id;

  /// Create a copy of ResolvedLinkDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  @pragma('vm:prefer-inline')
  $ResolvedLinkDto_PlaylistCopyWith<ResolvedLinkDto_Playlist> get copyWith =>
      _$ResolvedLinkDto_PlaylistCopyWithImpl<ResolvedLinkDto_Playlist>(
          this, _$identity);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is ResolvedLinkDto_Playlist &&
            (identical(other.id, id) || other.id == id));
  }

  @override
  int get hashCode {
    return Object.hash(runtimeType, id);
  }

  @override
  String toString() {
    return 'ResolvedLinkDto.playlist(id: $id)';
  }
}

/// @nodoc
abstract mixin class $ResolvedLinkDto_PlaylistCopyWith<$Res>
    implements $ResolvedLinkDtoCopyWith<$Res> {
  factory $ResolvedLinkDto_PlaylistCopyWith(ResolvedLinkDto_Playlist value,
          $Res Function(ResolvedLinkDto_Playlist) _then) =
      _$ResolvedLinkDto_PlaylistCopyWithImpl;
  @override
  @useResult
  $Res call({String id});
}

/// @nodoc
class _$ResolvedLinkDto_PlaylistCopyWithImpl<$Res>
    implements $ResolvedLinkDto_PlaylistCopyWith<$Res> {
  _$ResolvedLinkDto_PlaylistCopyWithImpl(this._self, this._then);

  final ResolvedLinkDto_Playlist _self;
  final $Res Function(ResolvedLinkDto_Playlist) _then;

  /// Create a copy of ResolvedLinkDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $Res call({
    Object? id = null,
  }) {
    return _then(ResolvedLinkDto_Playlist(
      id: null == id
          ? _self.id
          : id // ignore: cast_nullable_to_non_nullable
              as String,
    ));
  }
}

/// @nodoc

class ResolvedLinkDto_Artist extends ResolvedLinkDto {
  const ResolvedLinkDto_Artist({required this.id}) : super._();

  @override
  final String id;

  /// Create a copy of ResolvedLinkDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  @pragma('vm:prefer-inline')
  $ResolvedLinkDto_ArtistCopyWith<ResolvedLinkDto_Artist> get copyWith =>
      _$ResolvedLinkDto_ArtistCopyWithImpl<ResolvedLinkDto_Artist>(
          this, _$identity);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is ResolvedLinkDto_Artist &&
            (identical(other.id, id) || other.id == id));
  }

  @override
  int get hashCode {
    return Object.hash(runtimeType, id);
  }

  @override
  String toString() {
    return 'ResolvedLinkDto.artist(id: $id)';
  }
}

/// @nodoc
abstract mixin class $ResolvedLinkDto_ArtistCopyWith<$Res>
    implements $ResolvedLinkDtoCopyWith<$Res> {
  factory $ResolvedLinkDto_ArtistCopyWith(ResolvedLinkDto_Artist value,
          $Res Function(ResolvedLinkDto_Artist) _then) =
      _$ResolvedLinkDto_ArtistCopyWithImpl;
  @override
  @useResult
  $Res call({String id});
}

/// @nodoc
class _$ResolvedLinkDto_ArtistCopyWithImpl<$Res>
    implements $ResolvedLinkDto_ArtistCopyWith<$Res> {
  _$ResolvedLinkDto_ArtistCopyWithImpl(this._self, this._then);

  final ResolvedLinkDto_Artist _self;
  final $Res Function(ResolvedLinkDto_Artist) _then;

  /// Create a copy of ResolvedLinkDto
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $Res call({
    Object? id = null,
  }) {
    return _then(ResolvedLinkDto_Artist(
      id: null == id
          ? _self.id
          : id // ignore: cast_nullable_to_non_nullable
              as String,
    ));
  }
}

/// @nodoc
mixin _$TargetDto {
  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType && other is TargetDto);
  }

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() {
    return 'TargetDto()';
  }
}

/// @nodoc
class $TargetDtoCopyWith<$Res> {
  $TargetDtoCopyWith(TargetDto _, $Res Function(TargetDto) __);
}

/// Adds pattern-matching-related methods to [TargetDto].
extension TargetDtoPatterns on TargetDto {
  /// A variant of `map` that fallback to returning `orElse`.
  ///
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case final Subclass value:
  ///     return ...;
  ///   case _:
  ///     return orElse();
  /// }
  /// ```

  @optionalTypeArgs
  TResult maybeMap<TResult extends Object?>({
    TResult Function(TargetDto_Song value)? song,
    TResult Function(TargetDto_Album value)? album,
    TResult Function(TargetDto_Playlist value)? playlist,
    TResult Function(TargetDto_Artist value)? artist,
    required TResult orElse(),
  }) {
    final _that = this;
    switch (_that) {
      case TargetDto_Song() when song != null:
        return song(_that);
      case TargetDto_Album() when album != null:
        return album(_that);
      case TargetDto_Playlist() when playlist != null:
        return playlist(_that);
      case TargetDto_Artist() when artist != null:
        return artist(_that);
      case _:
        return orElse();
    }
  }

  /// A `switch`-like method, using callbacks.
  ///
  /// Callbacks receives the raw object, upcasted.
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case final Subclass value:
  ///     return ...;
  ///   case final Subclass2 value:
  ///     return ...;
  /// }
  /// ```

  @optionalTypeArgs
  TResult map<TResult extends Object?>({
    required TResult Function(TargetDto_Song value) song,
    required TResult Function(TargetDto_Album value) album,
    required TResult Function(TargetDto_Playlist value) playlist,
    required TResult Function(TargetDto_Artist value) artist,
  }) {
    final _that = this;
    switch (_that) {
      case TargetDto_Song():
        return song(_that);
      case TargetDto_Album():
        return album(_that);
      case TargetDto_Playlist():
        return playlist(_that);
      case TargetDto_Artist():
        return artist(_that);
    }
  }

  /// A variant of `map` that fallback to returning `null`.
  ///
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case final Subclass value:
  ///     return ...;
  ///   case _:
  ///     return null;
  /// }
  /// ```

  @optionalTypeArgs
  TResult? mapOrNull<TResult extends Object?>({
    TResult? Function(TargetDto_Song value)? song,
    TResult? Function(TargetDto_Album value)? album,
    TResult? Function(TargetDto_Playlist value)? playlist,
    TResult? Function(TargetDto_Artist value)? artist,
  }) {
    final _that = this;
    switch (_that) {
      case TargetDto_Song() when song != null:
        return song(_that);
      case TargetDto_Album() when album != null:
        return album(_that);
      case TargetDto_Playlist() when playlist != null:
        return playlist(_that);
      case TargetDto_Artist() when artist != null:
        return artist(_that);
      case _:
        return null;
    }
  }

  /// A variant of `when` that fallback to an `orElse` callback.
  ///
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case Subclass(:final field):
  ///     return ...;
  ///   case _:
  ///     return orElse();
  /// }
  /// ```

  @optionalTypeArgs
  TResult maybeWhen<TResult extends Object?>({
    TResult Function(TrackDto track)? song,
    TResult Function(String id)? album,
    TResult Function(String id)? playlist,
    TResult Function(String id)? artist,
    required TResult orElse(),
  }) {
    final _that = this;
    switch (_that) {
      case TargetDto_Song() when song != null:
        return song(_that.track);
      case TargetDto_Album() when album != null:
        return album(_that.id);
      case TargetDto_Playlist() when playlist != null:
        return playlist(_that.id);
      case TargetDto_Artist() when artist != null:
        return artist(_that.id);
      case _:
        return orElse();
    }
  }

  /// A `switch`-like method, using callbacks.
  ///
  /// As opposed to `map`, this offers destructuring.
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case Subclass(:final field):
  ///     return ...;
  ///   case Subclass2(:final field2):
  ///     return ...;
  /// }
  /// ```

  @optionalTypeArgs
  TResult when<TResult extends Object?>({
    required TResult Function(TrackDto track) song,
    required TResult Function(String id) album,
    required TResult Function(String id) playlist,
    required TResult Function(String id) artist,
  }) {
    final _that = this;
    switch (_that) {
      case TargetDto_Song():
        return song(_that.track);
      case TargetDto_Album():
        return album(_that.id);
      case TargetDto_Playlist():
        return playlist(_that.id);
      case TargetDto_Artist():
        return artist(_that.id);
    }
  }

  /// A variant of `when` that fallback to returning `null`
  ///
  /// It is equivalent to doing:
  /// ```dart
  /// switch (sealedClass) {
  ///   case Subclass(:final field):
  ///     return ...;
  ///   case _:
  ///     return null;
  /// }
  /// ```

  @optionalTypeArgs
  TResult? whenOrNull<TResult extends Object?>({
    TResult? Function(TrackDto track)? song,
    TResult? Function(String id)? album,
    TResult? Function(String id)? playlist,
    TResult? Function(String id)? artist,
  }) {
    final _that = this;
    switch (_that) {
      case TargetDto_Song() when song != null:
        return song(_that.track);
      case TargetDto_Album() when album != null:
        return album(_that.id);
      case TargetDto_Playlist() when playlist != null:
        return playlist(_that.id);
      case TargetDto_Artist() when artist != null:
        return artist(_that.id);
      case _:
        return null;
    }
  }
}

/// @nodoc

class TargetDto_Song extends TargetDto {
  const TargetDto_Song({required this.track}) : super._();

  final TrackDto track;

  /// Create a copy of TargetDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @pragma('vm:prefer-inline')
  $TargetDto_SongCopyWith<TargetDto_Song> get copyWith =>
      _$TargetDto_SongCopyWithImpl<TargetDto_Song>(this, _$identity);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is TargetDto_Song &&
            (identical(other.track, track) || other.track == track));
  }

  @override
  int get hashCode {
    return Object.hash(runtimeType, track);
  }

  @override
  String toString() {
    return 'TargetDto.song(track: $track)';
  }
}

/// @nodoc
abstract mixin class $TargetDto_SongCopyWith<$Res>
    implements $TargetDtoCopyWith<$Res> {
  factory $TargetDto_SongCopyWith(
          TargetDto_Song value, $Res Function(TargetDto_Song) _then) =
      _$TargetDto_SongCopyWithImpl;
  @useResult
  $Res call({TrackDto track});
}

/// @nodoc
class _$TargetDto_SongCopyWithImpl<$Res>
    implements $TargetDto_SongCopyWith<$Res> {
  _$TargetDto_SongCopyWithImpl(this._self, this._then);

  final TargetDto_Song _self;
  final $Res Function(TargetDto_Song) _then;

  /// Create a copy of TargetDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  $Res call({
    Object? track = null,
  }) {
    return _then(TargetDto_Song(
      track: null == track
          ? _self.track
          : track // ignore: cast_nullable_to_non_nullable
              as TrackDto,
    ));
  }
}

/// @nodoc

class TargetDto_Album extends TargetDto {
  const TargetDto_Album({required this.id}) : super._();

  final String id;

  /// Create a copy of TargetDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @pragma('vm:prefer-inline')
  $TargetDto_AlbumCopyWith<TargetDto_Album> get copyWith =>
      _$TargetDto_AlbumCopyWithImpl<TargetDto_Album>(this, _$identity);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is TargetDto_Album &&
            (identical(other.id, id) || other.id == id));
  }

  @override
  int get hashCode {
    return Object.hash(runtimeType, id);
  }

  @override
  String toString() {
    return 'TargetDto.album(id: $id)';
  }
}

/// @nodoc
abstract mixin class $TargetDto_AlbumCopyWith<$Res>
    implements $TargetDtoCopyWith<$Res> {
  factory $TargetDto_AlbumCopyWith(
          TargetDto_Album value, $Res Function(TargetDto_Album) _then) =
      _$TargetDto_AlbumCopyWithImpl;
  @useResult
  $Res call({String id});
}

/// @nodoc
class _$TargetDto_AlbumCopyWithImpl<$Res>
    implements $TargetDto_AlbumCopyWith<$Res> {
  _$TargetDto_AlbumCopyWithImpl(this._self, this._then);

  final TargetDto_Album _self;
  final $Res Function(TargetDto_Album) _then;

  /// Create a copy of TargetDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  $Res call({
    Object? id = null,
  }) {
    return _then(TargetDto_Album(
      id: null == id
          ? _self.id
          : id // ignore: cast_nullable_to_non_nullable
              as String,
    ));
  }
}

/// @nodoc

class TargetDto_Playlist extends TargetDto {
  const TargetDto_Playlist({required this.id}) : super._();

  final String id;

  /// Create a copy of TargetDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @pragma('vm:prefer-inline')
  $TargetDto_PlaylistCopyWith<TargetDto_Playlist> get copyWith =>
      _$TargetDto_PlaylistCopyWithImpl<TargetDto_Playlist>(this, _$identity);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is TargetDto_Playlist &&
            (identical(other.id, id) || other.id == id));
  }

  @override
  int get hashCode {
    return Object.hash(runtimeType, id);
  }

  @override
  String toString() {
    return 'TargetDto.playlist(id: $id)';
  }
}

/// @nodoc
abstract mixin class $TargetDto_PlaylistCopyWith<$Res>
    implements $TargetDtoCopyWith<$Res> {
  factory $TargetDto_PlaylistCopyWith(
          TargetDto_Playlist value, $Res Function(TargetDto_Playlist) _then) =
      _$TargetDto_PlaylistCopyWithImpl;
  @useResult
  $Res call({String id});
}

/// @nodoc
class _$TargetDto_PlaylistCopyWithImpl<$Res>
    implements $TargetDto_PlaylistCopyWith<$Res> {
  _$TargetDto_PlaylistCopyWithImpl(this._self, this._then);

  final TargetDto_Playlist _self;
  final $Res Function(TargetDto_Playlist) _then;

  /// Create a copy of TargetDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  $Res call({
    Object? id = null,
  }) {
    return _then(TargetDto_Playlist(
      id: null == id
          ? _self.id
          : id // ignore: cast_nullable_to_non_nullable
              as String,
    ));
  }
}

/// @nodoc

class TargetDto_Artist extends TargetDto {
  const TargetDto_Artist({required this.id}) : super._();

  final String id;

  /// Create a copy of TargetDto
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @pragma('vm:prefer-inline')
  $TargetDto_ArtistCopyWith<TargetDto_Artist> get copyWith =>
      _$TargetDto_ArtistCopyWithImpl<TargetDto_Artist>(this, _$identity);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is TargetDto_Artist &&
            (identical(other.id, id) || other.id == id));
  }

  @override
  int get hashCode {
    return Object.hash(runtimeType, id);
  }

  @override
  String toString() {
    return 'TargetDto.artist(id: $id)';
  }
}

/// @nodoc
abstract mixin class $TargetDto_ArtistCopyWith<$Res>
    implements $TargetDtoCopyWith<$Res> {
  factory $TargetDto_ArtistCopyWith(
          TargetDto_Artist value, $Res Function(TargetDto_Artist) _then) =
      _$TargetDto_ArtistCopyWithImpl;
  @useResult
  $Res call({String id});
}

/// @nodoc
class _$TargetDto_ArtistCopyWithImpl<$Res>
    implements $TargetDto_ArtistCopyWith<$Res> {
  _$TargetDto_ArtistCopyWithImpl(this._self, this._then);

  final TargetDto_Artist _self;
  final $Res Function(TargetDto_Artist) _then;

  /// Create a copy of TargetDto
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  $Res call({
    Object? id = null,
  }) {
    return _then(TargetDto_Artist(
      id: null == id
          ? _self.id
          : id // ignore: cast_nullable_to_non_nullable
              as String,
    ));
  }
}

// dart format on
