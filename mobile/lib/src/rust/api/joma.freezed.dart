// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'joma.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$JomaEvent {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JomaEvent);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'JomaEvent()';
}


}

/// @nodoc
class $JomaEventCopyWith<$Res>  {
$JomaEventCopyWith(JomaEvent _, $Res Function(JomaEvent) __);
}


/// Adds pattern-matching-related methods to [JomaEvent].
extension JomaEventPatterns on JomaEvent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( JomaEvent_AccountsChanged value)?  accountsChanged,TResult Function( JomaEvent_Registration value)?  registration,TResult Function( JomaEvent_ConversationReady value)?  conversationReady,TResult Function( JomaEvent_ConversationRequest value)?  conversationRequest,TResult Function( JomaEvent_ConversationRemoved value)?  conversationRemoved,TResult Function( JomaEvent_Loaded value)?  loaded,TResult Function( JomaEvent_Message value)?  message,TResult Function( JomaEvent_Updated value)?  updated,TResult Function( JomaEvent_Transfer value)?  transfer,TResult Function( JomaEvent_NameFound value)?  nameFound,TResult Function( JomaEvent_Profile value)?  profile,TResult Function( JomaEvent_AccountMessage value)?  accountMessage,TResult Function( JomaEvent_IncomingCall value)?  incomingCall,TResult Function( JomaEvent_CallState value)?  callState,required TResult orElse(),}){
final _that = this;
switch (_that) {
case JomaEvent_AccountsChanged() when accountsChanged != null:
return accountsChanged(_that);case JomaEvent_Registration() when registration != null:
return registration(_that);case JomaEvent_ConversationReady() when conversationReady != null:
return conversationReady(_that);case JomaEvent_ConversationRequest() when conversationRequest != null:
return conversationRequest(_that);case JomaEvent_ConversationRemoved() when conversationRemoved != null:
return conversationRemoved(_that);case JomaEvent_Loaded() when loaded != null:
return loaded(_that);case JomaEvent_Message() when message != null:
return message(_that);case JomaEvent_Updated() when updated != null:
return updated(_that);case JomaEvent_Transfer() when transfer != null:
return transfer(_that);case JomaEvent_NameFound() when nameFound != null:
return nameFound(_that);case JomaEvent_Profile() when profile != null:
return profile(_that);case JomaEvent_AccountMessage() when accountMessage != null:
return accountMessage(_that);case JomaEvent_IncomingCall() when incomingCall != null:
return incomingCall(_that);case JomaEvent_CallState() when callState != null:
return callState(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( JomaEvent_AccountsChanged value)  accountsChanged,required TResult Function( JomaEvent_Registration value)  registration,required TResult Function( JomaEvent_ConversationReady value)  conversationReady,required TResult Function( JomaEvent_ConversationRequest value)  conversationRequest,required TResult Function( JomaEvent_ConversationRemoved value)  conversationRemoved,required TResult Function( JomaEvent_Loaded value)  loaded,required TResult Function( JomaEvent_Message value)  message,required TResult Function( JomaEvent_Updated value)  updated,required TResult Function( JomaEvent_Transfer value)  transfer,required TResult Function( JomaEvent_NameFound value)  nameFound,required TResult Function( JomaEvent_Profile value)  profile,required TResult Function( JomaEvent_AccountMessage value)  accountMessage,required TResult Function( JomaEvent_IncomingCall value)  incomingCall,required TResult Function( JomaEvent_CallState value)  callState,}){
final _that = this;
switch (_that) {
case JomaEvent_AccountsChanged():
return accountsChanged(_that);case JomaEvent_Registration():
return registration(_that);case JomaEvent_ConversationReady():
return conversationReady(_that);case JomaEvent_ConversationRequest():
return conversationRequest(_that);case JomaEvent_ConversationRemoved():
return conversationRemoved(_that);case JomaEvent_Loaded():
return loaded(_that);case JomaEvent_Message():
return message(_that);case JomaEvent_Updated():
return updated(_that);case JomaEvent_Transfer():
return transfer(_that);case JomaEvent_NameFound():
return nameFound(_that);case JomaEvent_Profile():
return profile(_that);case JomaEvent_AccountMessage():
return accountMessage(_that);case JomaEvent_IncomingCall():
return incomingCall(_that);case JomaEvent_CallState():
return callState(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( JomaEvent_AccountsChanged value)?  accountsChanged,TResult? Function( JomaEvent_Registration value)?  registration,TResult? Function( JomaEvent_ConversationReady value)?  conversationReady,TResult? Function( JomaEvent_ConversationRequest value)?  conversationRequest,TResult? Function( JomaEvent_ConversationRemoved value)?  conversationRemoved,TResult? Function( JomaEvent_Loaded value)?  loaded,TResult? Function( JomaEvent_Message value)?  message,TResult? Function( JomaEvent_Updated value)?  updated,TResult? Function( JomaEvent_Transfer value)?  transfer,TResult? Function( JomaEvent_NameFound value)?  nameFound,TResult? Function( JomaEvent_Profile value)?  profile,TResult? Function( JomaEvent_AccountMessage value)?  accountMessage,TResult? Function( JomaEvent_IncomingCall value)?  incomingCall,TResult? Function( JomaEvent_CallState value)?  callState,}){
final _that = this;
switch (_that) {
case JomaEvent_AccountsChanged() when accountsChanged != null:
return accountsChanged(_that);case JomaEvent_Registration() when registration != null:
return registration(_that);case JomaEvent_ConversationReady() when conversationReady != null:
return conversationReady(_that);case JomaEvent_ConversationRequest() when conversationRequest != null:
return conversationRequest(_that);case JomaEvent_ConversationRemoved() when conversationRemoved != null:
return conversationRemoved(_that);case JomaEvent_Loaded() when loaded != null:
return loaded(_that);case JomaEvent_Message() when message != null:
return message(_that);case JomaEvent_Updated() when updated != null:
return updated(_that);case JomaEvent_Transfer() when transfer != null:
return transfer(_that);case JomaEvent_NameFound() when nameFound != null:
return nameFound(_that);case JomaEvent_Profile() when profile != null:
return profile(_that);case JomaEvent_AccountMessage() when accountMessage != null:
return accountMessage(_that);case JomaEvent_IncomingCall() when incomingCall != null:
return incomingCall(_that);case JomaEvent_CallState() when callState != null:
return callState(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  accountsChanged,TResult Function( String account,  String state)?  registration,TResult Function( String account,  String conversation)?  conversationReady,TResult Function( String account,  String conversation,  String from)?  conversationRequest,TResult Function( String account,  String conversation)?  conversationRemoved,TResult Function( String account,  String conversation,  List<Message> messages)?  loaded,TResult Function( String account,  String conversation,  Message message)?  message,TResult Function( String account,  String conversation,  Message message)?  updated,TResult Function( String account,  String conversation,  String interaction,  String file,  TransferState state,  String path)?  transfer,TResult Function( String account,  String query,  int state,  String address,  String name)?  nameFound,TResult Function( String account,  String uri,  String name)?  profile,TResult Function( String account,  String from,  Map<String, String> payloads)?  accountMessage,TResult Function( String account,  String call,  String from,  bool video)?  incomingCall,TResult Function( String account,  String call,  String state)?  callState,required TResult orElse(),}) {final _that = this;
switch (_that) {
case JomaEvent_AccountsChanged() when accountsChanged != null:
return accountsChanged();case JomaEvent_Registration() when registration != null:
return registration(_that.account,_that.state);case JomaEvent_ConversationReady() when conversationReady != null:
return conversationReady(_that.account,_that.conversation);case JomaEvent_ConversationRequest() when conversationRequest != null:
return conversationRequest(_that.account,_that.conversation,_that.from);case JomaEvent_ConversationRemoved() when conversationRemoved != null:
return conversationRemoved(_that.account,_that.conversation);case JomaEvent_Loaded() when loaded != null:
return loaded(_that.account,_that.conversation,_that.messages);case JomaEvent_Message() when message != null:
return message(_that.account,_that.conversation,_that.message);case JomaEvent_Updated() when updated != null:
return updated(_that.account,_that.conversation,_that.message);case JomaEvent_Transfer() when transfer != null:
return transfer(_that.account,_that.conversation,_that.interaction,_that.file,_that.state,_that.path);case JomaEvent_NameFound() when nameFound != null:
return nameFound(_that.account,_that.query,_that.state,_that.address,_that.name);case JomaEvent_Profile() when profile != null:
return profile(_that.account,_that.uri,_that.name);case JomaEvent_AccountMessage() when accountMessage != null:
return accountMessage(_that.account,_that.from,_that.payloads);case JomaEvent_IncomingCall() when incomingCall != null:
return incomingCall(_that.account,_that.call,_that.from,_that.video);case JomaEvent_CallState() when callState != null:
return callState(_that.account,_that.call,_that.state);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  accountsChanged,required TResult Function( String account,  String state)  registration,required TResult Function( String account,  String conversation)  conversationReady,required TResult Function( String account,  String conversation,  String from)  conversationRequest,required TResult Function( String account,  String conversation)  conversationRemoved,required TResult Function( String account,  String conversation,  List<Message> messages)  loaded,required TResult Function( String account,  String conversation,  Message message)  message,required TResult Function( String account,  String conversation,  Message message)  updated,required TResult Function( String account,  String conversation,  String interaction,  String file,  TransferState state,  String path)  transfer,required TResult Function( String account,  String query,  int state,  String address,  String name)  nameFound,required TResult Function( String account,  String uri,  String name)  profile,required TResult Function( String account,  String from,  Map<String, String> payloads)  accountMessage,required TResult Function( String account,  String call,  String from,  bool video)  incomingCall,required TResult Function( String account,  String call,  String state)  callState,}) {final _that = this;
switch (_that) {
case JomaEvent_AccountsChanged():
return accountsChanged();case JomaEvent_Registration():
return registration(_that.account,_that.state);case JomaEvent_ConversationReady():
return conversationReady(_that.account,_that.conversation);case JomaEvent_ConversationRequest():
return conversationRequest(_that.account,_that.conversation,_that.from);case JomaEvent_ConversationRemoved():
return conversationRemoved(_that.account,_that.conversation);case JomaEvent_Loaded():
return loaded(_that.account,_that.conversation,_that.messages);case JomaEvent_Message():
return message(_that.account,_that.conversation,_that.message);case JomaEvent_Updated():
return updated(_that.account,_that.conversation,_that.message);case JomaEvent_Transfer():
return transfer(_that.account,_that.conversation,_that.interaction,_that.file,_that.state,_that.path);case JomaEvent_NameFound():
return nameFound(_that.account,_that.query,_that.state,_that.address,_that.name);case JomaEvent_Profile():
return profile(_that.account,_that.uri,_that.name);case JomaEvent_AccountMessage():
return accountMessage(_that.account,_that.from,_that.payloads);case JomaEvent_IncomingCall():
return incomingCall(_that.account,_that.call,_that.from,_that.video);case JomaEvent_CallState():
return callState(_that.account,_that.call,_that.state);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  accountsChanged,TResult? Function( String account,  String state)?  registration,TResult? Function( String account,  String conversation)?  conversationReady,TResult? Function( String account,  String conversation,  String from)?  conversationRequest,TResult? Function( String account,  String conversation)?  conversationRemoved,TResult? Function( String account,  String conversation,  List<Message> messages)?  loaded,TResult? Function( String account,  String conversation,  Message message)?  message,TResult? Function( String account,  String conversation,  Message message)?  updated,TResult? Function( String account,  String conversation,  String interaction,  String file,  TransferState state,  String path)?  transfer,TResult? Function( String account,  String query,  int state,  String address,  String name)?  nameFound,TResult? Function( String account,  String uri,  String name)?  profile,TResult? Function( String account,  String from,  Map<String, String> payloads)?  accountMessage,TResult? Function( String account,  String call,  String from,  bool video)?  incomingCall,TResult? Function( String account,  String call,  String state)?  callState,}) {final _that = this;
switch (_that) {
case JomaEvent_AccountsChanged() when accountsChanged != null:
return accountsChanged();case JomaEvent_Registration() when registration != null:
return registration(_that.account,_that.state);case JomaEvent_ConversationReady() when conversationReady != null:
return conversationReady(_that.account,_that.conversation);case JomaEvent_ConversationRequest() when conversationRequest != null:
return conversationRequest(_that.account,_that.conversation,_that.from);case JomaEvent_ConversationRemoved() when conversationRemoved != null:
return conversationRemoved(_that.account,_that.conversation);case JomaEvent_Loaded() when loaded != null:
return loaded(_that.account,_that.conversation,_that.messages);case JomaEvent_Message() when message != null:
return message(_that.account,_that.conversation,_that.message);case JomaEvent_Updated() when updated != null:
return updated(_that.account,_that.conversation,_that.message);case JomaEvent_Transfer() when transfer != null:
return transfer(_that.account,_that.conversation,_that.interaction,_that.file,_that.state,_that.path);case JomaEvent_NameFound() when nameFound != null:
return nameFound(_that.account,_that.query,_that.state,_that.address,_that.name);case JomaEvent_Profile() when profile != null:
return profile(_that.account,_that.uri,_that.name);case JomaEvent_AccountMessage() when accountMessage != null:
return accountMessage(_that.account,_that.from,_that.payloads);case JomaEvent_IncomingCall() when incomingCall != null:
return incomingCall(_that.account,_that.call,_that.from,_that.video);case JomaEvent_CallState() when callState != null:
return callState(_that.account,_that.call,_that.state);case _:
  return null;

}
}

}

/// @nodoc


class JomaEvent_AccountsChanged extends JomaEvent {
  const JomaEvent_AccountsChanged(): super._();
  






@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JomaEvent_AccountsChanged);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'JomaEvent.accountsChanged()';
}


}




/// @nodoc


class JomaEvent_Registration extends JomaEvent {
  const JomaEvent_Registration({required this.account, required this.state}): super._();
  

 final  String account;
 final  String state;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JomaEvent_RegistrationCopyWith<JomaEvent_Registration> get copyWith => _$JomaEvent_RegistrationCopyWithImpl<JomaEvent_Registration>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JomaEvent_Registration&&(identical(other.account, account) || other.account == account)&&(identical(other.state, state) || other.state == state));
}


@override
int get hashCode => Object.hash(runtimeType,account,state);

@override
String toString() {
  return 'JomaEvent.registration(account: $account, state: $state)';
}


}

/// @nodoc
abstract mixin class $JomaEvent_RegistrationCopyWith<$Res> implements $JomaEventCopyWith<$Res> {
  factory $JomaEvent_RegistrationCopyWith(JomaEvent_Registration value, $Res Function(JomaEvent_Registration) _then) = _$JomaEvent_RegistrationCopyWithImpl;
@useResult
$Res call({
 String account, String state
});




}
/// @nodoc
class _$JomaEvent_RegistrationCopyWithImpl<$Res>
    implements $JomaEvent_RegistrationCopyWith<$Res> {
  _$JomaEvent_RegistrationCopyWithImpl(this._self, this._then);

  final JomaEvent_Registration _self;
  final $Res Function(JomaEvent_Registration) _then;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,Object? state = null,}) {
  return _then(JomaEvent_Registration(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class JomaEvent_ConversationReady extends JomaEvent {
  const JomaEvent_ConversationReady({required this.account, required this.conversation}): super._();
  

 final  String account;
 final  String conversation;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JomaEvent_ConversationReadyCopyWith<JomaEvent_ConversationReady> get copyWith => _$JomaEvent_ConversationReadyCopyWithImpl<JomaEvent_ConversationReady>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JomaEvent_ConversationReady&&(identical(other.account, account) || other.account == account)&&(identical(other.conversation, conversation) || other.conversation == conversation));
}


@override
int get hashCode => Object.hash(runtimeType,account,conversation);

@override
String toString() {
  return 'JomaEvent.conversationReady(account: $account, conversation: $conversation)';
}


}

/// @nodoc
abstract mixin class $JomaEvent_ConversationReadyCopyWith<$Res> implements $JomaEventCopyWith<$Res> {
  factory $JomaEvent_ConversationReadyCopyWith(JomaEvent_ConversationReady value, $Res Function(JomaEvent_ConversationReady) _then) = _$JomaEvent_ConversationReadyCopyWithImpl;
@useResult
$Res call({
 String account, String conversation
});




}
/// @nodoc
class _$JomaEvent_ConversationReadyCopyWithImpl<$Res>
    implements $JomaEvent_ConversationReadyCopyWith<$Res> {
  _$JomaEvent_ConversationReadyCopyWithImpl(this._self, this._then);

  final JomaEvent_ConversationReady _self;
  final $Res Function(JomaEvent_ConversationReady) _then;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,Object? conversation = null,}) {
  return _then(JomaEvent_ConversationReady(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,conversation: null == conversation ? _self.conversation : conversation // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class JomaEvent_ConversationRequest extends JomaEvent {
  const JomaEvent_ConversationRequest({required this.account, required this.conversation, required this.from}): super._();
  

 final  String account;
 final  String conversation;
 final  String from;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JomaEvent_ConversationRequestCopyWith<JomaEvent_ConversationRequest> get copyWith => _$JomaEvent_ConversationRequestCopyWithImpl<JomaEvent_ConversationRequest>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JomaEvent_ConversationRequest&&(identical(other.account, account) || other.account == account)&&(identical(other.conversation, conversation) || other.conversation == conversation)&&(identical(other.from, from) || other.from == from));
}


@override
int get hashCode => Object.hash(runtimeType,account,conversation,from);

@override
String toString() {
  return 'JomaEvent.conversationRequest(account: $account, conversation: $conversation, from: $from)';
}


}

/// @nodoc
abstract mixin class $JomaEvent_ConversationRequestCopyWith<$Res> implements $JomaEventCopyWith<$Res> {
  factory $JomaEvent_ConversationRequestCopyWith(JomaEvent_ConversationRequest value, $Res Function(JomaEvent_ConversationRequest) _then) = _$JomaEvent_ConversationRequestCopyWithImpl;
@useResult
$Res call({
 String account, String conversation, String from
});




}
/// @nodoc
class _$JomaEvent_ConversationRequestCopyWithImpl<$Res>
    implements $JomaEvent_ConversationRequestCopyWith<$Res> {
  _$JomaEvent_ConversationRequestCopyWithImpl(this._self, this._then);

  final JomaEvent_ConversationRequest _self;
  final $Res Function(JomaEvent_ConversationRequest) _then;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,Object? conversation = null,Object? from = null,}) {
  return _then(JomaEvent_ConversationRequest(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,conversation: null == conversation ? _self.conversation : conversation // ignore: cast_nullable_to_non_nullable
as String,from: null == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class JomaEvent_ConversationRemoved extends JomaEvent {
  const JomaEvent_ConversationRemoved({required this.account, required this.conversation}): super._();
  

 final  String account;
 final  String conversation;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JomaEvent_ConversationRemovedCopyWith<JomaEvent_ConversationRemoved> get copyWith => _$JomaEvent_ConversationRemovedCopyWithImpl<JomaEvent_ConversationRemoved>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JomaEvent_ConversationRemoved&&(identical(other.account, account) || other.account == account)&&(identical(other.conversation, conversation) || other.conversation == conversation));
}


@override
int get hashCode => Object.hash(runtimeType,account,conversation);

@override
String toString() {
  return 'JomaEvent.conversationRemoved(account: $account, conversation: $conversation)';
}


}

/// @nodoc
abstract mixin class $JomaEvent_ConversationRemovedCopyWith<$Res> implements $JomaEventCopyWith<$Res> {
  factory $JomaEvent_ConversationRemovedCopyWith(JomaEvent_ConversationRemoved value, $Res Function(JomaEvent_ConversationRemoved) _then) = _$JomaEvent_ConversationRemovedCopyWithImpl;
@useResult
$Res call({
 String account, String conversation
});




}
/// @nodoc
class _$JomaEvent_ConversationRemovedCopyWithImpl<$Res>
    implements $JomaEvent_ConversationRemovedCopyWith<$Res> {
  _$JomaEvent_ConversationRemovedCopyWithImpl(this._self, this._then);

  final JomaEvent_ConversationRemoved _self;
  final $Res Function(JomaEvent_ConversationRemoved) _then;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,Object? conversation = null,}) {
  return _then(JomaEvent_ConversationRemoved(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,conversation: null == conversation ? _self.conversation : conversation // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class JomaEvent_Loaded extends JomaEvent {
  const JomaEvent_Loaded({required this.account, required this.conversation, required  List<Message> messages}): _messages = messages,super._();
  

 final  String account;
 final  String conversation;
 final  List<Message> _messages;
 List<Message> get messages {
  if (_messages is EqualUnmodifiableListView) return _messages;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_messages);
}


/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JomaEvent_LoadedCopyWith<JomaEvent_Loaded> get copyWith => _$JomaEvent_LoadedCopyWithImpl<JomaEvent_Loaded>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JomaEvent_Loaded&&(identical(other.account, account) || other.account == account)&&(identical(other.conversation, conversation) || other.conversation == conversation)&&const DeepCollectionEquality().equals(other._messages, _messages));
}


@override
int get hashCode => Object.hash(runtimeType,account,conversation,const DeepCollectionEquality().hash(_messages));

@override
String toString() {
  return 'JomaEvent.loaded(account: $account, conversation: $conversation, messages: $messages)';
}


}

/// @nodoc
abstract mixin class $JomaEvent_LoadedCopyWith<$Res> implements $JomaEventCopyWith<$Res> {
  factory $JomaEvent_LoadedCopyWith(JomaEvent_Loaded value, $Res Function(JomaEvent_Loaded) _then) = _$JomaEvent_LoadedCopyWithImpl;
@useResult
$Res call({
 String account, String conversation, List<Message> messages
});




}
/// @nodoc
class _$JomaEvent_LoadedCopyWithImpl<$Res>
    implements $JomaEvent_LoadedCopyWith<$Res> {
  _$JomaEvent_LoadedCopyWithImpl(this._self, this._then);

  final JomaEvent_Loaded _self;
  final $Res Function(JomaEvent_Loaded) _then;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,Object? conversation = null,Object? messages = null,}) {
  return _then(JomaEvent_Loaded(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,conversation: null == conversation ? _self.conversation : conversation // ignore: cast_nullable_to_non_nullable
as String,messages: null == messages ? _self._messages : messages // ignore: cast_nullable_to_non_nullable
as List<Message>,
  ));
}


}

/// @nodoc


class JomaEvent_Message extends JomaEvent {
  const JomaEvent_Message({required this.account, required this.conversation, required this.message}): super._();
  

 final  String account;
 final  String conversation;
 final  Message message;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JomaEvent_MessageCopyWith<JomaEvent_Message> get copyWith => _$JomaEvent_MessageCopyWithImpl<JomaEvent_Message>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JomaEvent_Message&&(identical(other.account, account) || other.account == account)&&(identical(other.conversation, conversation) || other.conversation == conversation)&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode => Object.hash(runtimeType,account,conversation,message);

@override
String toString() {
  return 'JomaEvent.message(account: $account, conversation: $conversation, message: $message)';
}


}

/// @nodoc
abstract mixin class $JomaEvent_MessageCopyWith<$Res> implements $JomaEventCopyWith<$Res> {
  factory $JomaEvent_MessageCopyWith(JomaEvent_Message value, $Res Function(JomaEvent_Message) _then) = _$JomaEvent_MessageCopyWithImpl;
@useResult
$Res call({
 String account, String conversation, Message message
});




}
/// @nodoc
class _$JomaEvent_MessageCopyWithImpl<$Res>
    implements $JomaEvent_MessageCopyWith<$Res> {
  _$JomaEvent_MessageCopyWithImpl(this._self, this._then);

  final JomaEvent_Message _self;
  final $Res Function(JomaEvent_Message) _then;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,Object? conversation = null,Object? message = null,}) {
  return _then(JomaEvent_Message(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,conversation: null == conversation ? _self.conversation : conversation // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as Message,
  ));
}


}

/// @nodoc


class JomaEvent_Updated extends JomaEvent {
  const JomaEvent_Updated({required this.account, required this.conversation, required this.message}): super._();
  

 final  String account;
 final  String conversation;
 final  Message message;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JomaEvent_UpdatedCopyWith<JomaEvent_Updated> get copyWith => _$JomaEvent_UpdatedCopyWithImpl<JomaEvent_Updated>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JomaEvent_Updated&&(identical(other.account, account) || other.account == account)&&(identical(other.conversation, conversation) || other.conversation == conversation)&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode => Object.hash(runtimeType,account,conversation,message);

@override
String toString() {
  return 'JomaEvent.updated(account: $account, conversation: $conversation, message: $message)';
}


}

/// @nodoc
abstract mixin class $JomaEvent_UpdatedCopyWith<$Res> implements $JomaEventCopyWith<$Res> {
  factory $JomaEvent_UpdatedCopyWith(JomaEvent_Updated value, $Res Function(JomaEvent_Updated) _then) = _$JomaEvent_UpdatedCopyWithImpl;
@useResult
$Res call({
 String account, String conversation, Message message
});




}
/// @nodoc
class _$JomaEvent_UpdatedCopyWithImpl<$Res>
    implements $JomaEvent_UpdatedCopyWith<$Res> {
  _$JomaEvent_UpdatedCopyWithImpl(this._self, this._then);

  final JomaEvent_Updated _self;
  final $Res Function(JomaEvent_Updated) _then;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,Object? conversation = null,Object? message = null,}) {
  return _then(JomaEvent_Updated(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,conversation: null == conversation ? _self.conversation : conversation // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as Message,
  ));
}


}

/// @nodoc


class JomaEvent_Transfer extends JomaEvent {
  const JomaEvent_Transfer({required this.account, required this.conversation, required this.interaction, required this.file, required this.state, required this.path}): super._();
  

 final  String account;
 final  String conversation;
 final  String interaction;
 final  String file;
 final  TransferState state;
 final  String path;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JomaEvent_TransferCopyWith<JomaEvent_Transfer> get copyWith => _$JomaEvent_TransferCopyWithImpl<JomaEvent_Transfer>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JomaEvent_Transfer&&(identical(other.account, account) || other.account == account)&&(identical(other.conversation, conversation) || other.conversation == conversation)&&(identical(other.interaction, interaction) || other.interaction == interaction)&&(identical(other.file, file) || other.file == file)&&(identical(other.state, state) || other.state == state)&&(identical(other.path, path) || other.path == path));
}


@override
int get hashCode => Object.hash(runtimeType,account,conversation,interaction,file,state,path);

@override
String toString() {
  return 'JomaEvent.transfer(account: $account, conversation: $conversation, interaction: $interaction, file: $file, state: $state, path: $path)';
}


}

/// @nodoc
abstract mixin class $JomaEvent_TransferCopyWith<$Res> implements $JomaEventCopyWith<$Res> {
  factory $JomaEvent_TransferCopyWith(JomaEvent_Transfer value, $Res Function(JomaEvent_Transfer) _then) = _$JomaEvent_TransferCopyWithImpl;
@useResult
$Res call({
 String account, String conversation, String interaction, String file, TransferState state, String path
});




}
/// @nodoc
class _$JomaEvent_TransferCopyWithImpl<$Res>
    implements $JomaEvent_TransferCopyWith<$Res> {
  _$JomaEvent_TransferCopyWithImpl(this._self, this._then);

  final JomaEvent_Transfer _self;
  final $Res Function(JomaEvent_Transfer) _then;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,Object? conversation = null,Object? interaction = null,Object? file = null,Object? state = null,Object? path = null,}) {
  return _then(JomaEvent_Transfer(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,conversation: null == conversation ? _self.conversation : conversation // ignore: cast_nullable_to_non_nullable
as String,interaction: null == interaction ? _self.interaction : interaction // ignore: cast_nullable_to_non_nullable
as String,file: null == file ? _self.file : file // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as TransferState,path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class JomaEvent_NameFound extends JomaEvent {
  const JomaEvent_NameFound({required this.account, required this.query, required this.state, required this.address, required this.name}): super._();
  

 final  String account;
 final  String query;
 final  int state;
 final  String address;
 final  String name;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JomaEvent_NameFoundCopyWith<JomaEvent_NameFound> get copyWith => _$JomaEvent_NameFoundCopyWithImpl<JomaEvent_NameFound>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JomaEvent_NameFound&&(identical(other.account, account) || other.account == account)&&(identical(other.query, query) || other.query == query)&&(identical(other.state, state) || other.state == state)&&(identical(other.address, address) || other.address == address)&&(identical(other.name, name) || other.name == name));
}


@override
int get hashCode => Object.hash(runtimeType,account,query,state,address,name);

@override
String toString() {
  return 'JomaEvent.nameFound(account: $account, query: $query, state: $state, address: $address, name: $name)';
}


}

/// @nodoc
abstract mixin class $JomaEvent_NameFoundCopyWith<$Res> implements $JomaEventCopyWith<$Res> {
  factory $JomaEvent_NameFoundCopyWith(JomaEvent_NameFound value, $Res Function(JomaEvent_NameFound) _then) = _$JomaEvent_NameFoundCopyWithImpl;
@useResult
$Res call({
 String account, String query, int state, String address, String name
});




}
/// @nodoc
class _$JomaEvent_NameFoundCopyWithImpl<$Res>
    implements $JomaEvent_NameFoundCopyWith<$Res> {
  _$JomaEvent_NameFoundCopyWithImpl(this._self, this._then);

  final JomaEvent_NameFound _self;
  final $Res Function(JomaEvent_NameFound) _then;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,Object? query = null,Object? state = null,Object? address = null,Object? name = null,}) {
  return _then(JomaEvent_NameFound(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,query: null == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as int,address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class JomaEvent_Profile extends JomaEvent {
  const JomaEvent_Profile({required this.account, required this.uri, required this.name}): super._();
  

 final  String account;
 final  String uri;
 final  String name;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JomaEvent_ProfileCopyWith<JomaEvent_Profile> get copyWith => _$JomaEvent_ProfileCopyWithImpl<JomaEvent_Profile>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JomaEvent_Profile&&(identical(other.account, account) || other.account == account)&&(identical(other.uri, uri) || other.uri == uri)&&(identical(other.name, name) || other.name == name));
}


@override
int get hashCode => Object.hash(runtimeType,account,uri,name);

@override
String toString() {
  return 'JomaEvent.profile(account: $account, uri: $uri, name: $name)';
}


}

/// @nodoc
abstract mixin class $JomaEvent_ProfileCopyWith<$Res> implements $JomaEventCopyWith<$Res> {
  factory $JomaEvent_ProfileCopyWith(JomaEvent_Profile value, $Res Function(JomaEvent_Profile) _then) = _$JomaEvent_ProfileCopyWithImpl;
@useResult
$Res call({
 String account, String uri, String name
});




}
/// @nodoc
class _$JomaEvent_ProfileCopyWithImpl<$Res>
    implements $JomaEvent_ProfileCopyWith<$Res> {
  _$JomaEvent_ProfileCopyWithImpl(this._self, this._then);

  final JomaEvent_Profile _self;
  final $Res Function(JomaEvent_Profile) _then;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,Object? uri = null,Object? name = null,}) {
  return _then(JomaEvent_Profile(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,uri: null == uri ? _self.uri : uri // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class JomaEvent_AccountMessage extends JomaEvent {
  const JomaEvent_AccountMessage({required this.account, required this.from, required  Map<String, String> payloads}): _payloads = payloads,super._();
  

 final  String account;
 final  String from;
 final  Map<String, String> _payloads;
 Map<String, String> get payloads {
  if (_payloads is EqualUnmodifiableMapView) return _payloads;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_payloads);
}


/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JomaEvent_AccountMessageCopyWith<JomaEvent_AccountMessage> get copyWith => _$JomaEvent_AccountMessageCopyWithImpl<JomaEvent_AccountMessage>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JomaEvent_AccountMessage&&(identical(other.account, account) || other.account == account)&&(identical(other.from, from) || other.from == from)&&const DeepCollectionEquality().equals(other._payloads, _payloads));
}


@override
int get hashCode => Object.hash(runtimeType,account,from,const DeepCollectionEquality().hash(_payloads));

@override
String toString() {
  return 'JomaEvent.accountMessage(account: $account, from: $from, payloads: $payloads)';
}


}

/// @nodoc
abstract mixin class $JomaEvent_AccountMessageCopyWith<$Res> implements $JomaEventCopyWith<$Res> {
  factory $JomaEvent_AccountMessageCopyWith(JomaEvent_AccountMessage value, $Res Function(JomaEvent_AccountMessage) _then) = _$JomaEvent_AccountMessageCopyWithImpl;
@useResult
$Res call({
 String account, String from, Map<String, String> payloads
});




}
/// @nodoc
class _$JomaEvent_AccountMessageCopyWithImpl<$Res>
    implements $JomaEvent_AccountMessageCopyWith<$Res> {
  _$JomaEvent_AccountMessageCopyWithImpl(this._self, this._then);

  final JomaEvent_AccountMessage _self;
  final $Res Function(JomaEvent_AccountMessage) _then;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,Object? from = null,Object? payloads = null,}) {
  return _then(JomaEvent_AccountMessage(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,from: null == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as String,payloads: null == payloads ? _self._payloads : payloads // ignore: cast_nullable_to_non_nullable
as Map<String, String>,
  ));
}


}

/// @nodoc


class JomaEvent_IncomingCall extends JomaEvent {
  const JomaEvent_IncomingCall({required this.account, required this.call, required this.from, required this.video}): super._();
  

 final  String account;
 final  String call;
 final  String from;
 final  bool video;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JomaEvent_IncomingCallCopyWith<JomaEvent_IncomingCall> get copyWith => _$JomaEvent_IncomingCallCopyWithImpl<JomaEvent_IncomingCall>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JomaEvent_IncomingCall&&(identical(other.account, account) || other.account == account)&&(identical(other.call, call) || other.call == call)&&(identical(other.from, from) || other.from == from)&&(identical(other.video, video) || other.video == video));
}


@override
int get hashCode => Object.hash(runtimeType,account,call,from,video);

@override
String toString() {
  return 'JomaEvent.incomingCall(account: $account, call: $call, from: $from, video: $video)';
}


}

/// @nodoc
abstract mixin class $JomaEvent_IncomingCallCopyWith<$Res> implements $JomaEventCopyWith<$Res> {
  factory $JomaEvent_IncomingCallCopyWith(JomaEvent_IncomingCall value, $Res Function(JomaEvent_IncomingCall) _then) = _$JomaEvent_IncomingCallCopyWithImpl;
@useResult
$Res call({
 String account, String call, String from, bool video
});




}
/// @nodoc
class _$JomaEvent_IncomingCallCopyWithImpl<$Res>
    implements $JomaEvent_IncomingCallCopyWith<$Res> {
  _$JomaEvent_IncomingCallCopyWithImpl(this._self, this._then);

  final JomaEvent_IncomingCall _self;
  final $Res Function(JomaEvent_IncomingCall) _then;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,Object? call = null,Object? from = null,Object? video = null,}) {
  return _then(JomaEvent_IncomingCall(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,call: null == call ? _self.call : call // ignore: cast_nullable_to_non_nullable
as String,from: null == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as String,video: null == video ? _self.video : video // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class JomaEvent_CallState extends JomaEvent {
  const JomaEvent_CallState({required this.account, required this.call, required this.state}): super._();
  

 final  String account;
 final  String call;
 final  String state;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JomaEvent_CallStateCopyWith<JomaEvent_CallState> get copyWith => _$JomaEvent_CallStateCopyWithImpl<JomaEvent_CallState>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JomaEvent_CallState&&(identical(other.account, account) || other.account == account)&&(identical(other.call, call) || other.call == call)&&(identical(other.state, state) || other.state == state));
}


@override
int get hashCode => Object.hash(runtimeType,account,call,state);

@override
String toString() {
  return 'JomaEvent.callState(account: $account, call: $call, state: $state)';
}


}

/// @nodoc
abstract mixin class $JomaEvent_CallStateCopyWith<$Res> implements $JomaEventCopyWith<$Res> {
  factory $JomaEvent_CallStateCopyWith(JomaEvent_CallState value, $Res Function(JomaEvent_CallState) _then) = _$JomaEvent_CallStateCopyWithImpl;
@useResult
$Res call({
 String account, String call, String state
});




}
/// @nodoc
class _$JomaEvent_CallStateCopyWithImpl<$Res>
    implements $JomaEvent_CallStateCopyWith<$Res> {
  _$JomaEvent_CallStateCopyWithImpl(this._self, this._then);

  final JomaEvent_CallState _self;
  final $Res Function(JomaEvent_CallState) _then;

/// Create a copy of JomaEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,Object? call = null,Object? state = null,}) {
  return _then(JomaEvent_CallState(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,call: null == call ? _self.call : call // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
