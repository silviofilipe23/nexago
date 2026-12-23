/// O que a tela "Equipes inscritas" (visual Álbum) mostra, já em texto.
///
/// Só dados: quem decide é `enrolled_album_logic.dart`, quem desenha são os
/// widgets em `presentation/widgets/tournament_enrolled/`. Nenhum widget faz
/// conta nem escolhe palavra.
library;

import 'package:flutter/foundation.dart';

/// Tom de uma linha de apoio (vagas, situação no trilho).
enum EnrolledAlbumTone {
  /// Informação neutra.
  muted,

  /// Pede atenção: últimas vagas, lotada.
  warning,
}

/// Em que grupo a categoria cai para quem olha (folha "Categorias").
enum EnrolledAlbumGroup {
  /// Inscrito ou na fila.
  mine,

  /// Pode entrar (com vaga ou pela fila).
  playable,

  /// Só acompanha: gênero, nível, idade, prazo ou lotação não deixam.
  watching,
}

/// A tela inteira.
@immutable
class EnrolledAlbumView {
  const EnrolledAlbumView({
    required this.tournamentName,
    required this.categories,
    required this.initialCategoryId,
    this.deadlineLine,
    this.groups = const [],
    this.everyone = const [],
    this.isRosterHidden = false,
    this.refreshAt,
  });

  final String tournamentName;

  /// Próximo instante em que a tela muda sozinha (as inscrições abrem ou o
  /// prazo vence); nulo quando não há nenhum pela frente. A página se refaz
  /// nessa hora, para não oferecer inscrição depois do prazo.
  final DateTime? refreshAt;

  /// "Inscrições até 10 jan", "Inscrições encerradas"; nulo sem prazo.
  final String? deadlineLine;

  /// Na ordem de quem olha: a dele, as que pode entrar, as lotadas, as que só
  /// acompanha. Vazia quando o torneio não tem categoria.
  final List<EnrolledAlbumCategory> categories;

  /// Onde a tela abre: a categoria do atleta logado, senão a primeira.
  final String initialCategoryId;

  /// A folha "Categorias", só os grupos que têm alguma.
  final List<EnrolledAlbumCategoryGroup> groups;

  /// Todo mundo do torneio, uma vez cada, com [EnrolledAlbumPerson.whereLine].
  /// É o que a busca mostra antes de digitar.
  final List<EnrolledAlbumPerson> everyone;

  /// O organizador escondeu a lista (`enrolledTeamsVisible == false`).
  final bool isRosterHidden;

  EnrolledAlbumCategory? categoryById(String id) {
    for (final category in categories) {
      if (category.id == id) return category;
    }
    return null;
  }
}

/// Um título da folha "Categorias" e as categorias dele, na ordem da tela.
@immutable
class EnrolledAlbumCategoryGroup {
  const EnrolledAlbumCategoryGroup({
    required this.title,
    required this.categoryIds,
  });

  /// "Você está dentro", "Você pode jogar", "Para acompanhar".
  final String title;
  final List<String> categoryIds;
}

/// Uma categoria: o que o cabeçalho, a grade, o trilho e a base mostram.
@immutable
class EnrolledAlbumCategory {
  const EnrolledAlbumCategory({
    required this.id,
    required this.name,
    required this.teamSize,
    required this.unitLabel,
    required this.countLine,
    required this.sheetCounter,
    required this.railStatus,
    required this.group,
    this.spotsLine,
    this.spotsTone = EnrolledAlbumTone.muted,
    this.railTone = EnrolledAlbumTone.muted,
    this.canEnter = false,
    this.tiles = const [],
    this.slots = const [],
    this.people = const [],
    this.action,
    this.blockedLine,
    this.inviteMessage,
  });

  final String id;
  final String name;

  /// Atletas por inscrição: 1 (individual), 2 (dupla), 3 ou mais (equipe).
  final int teamSize;

  /// Rótulo do lado esquerdo do controle: "Duplas", "Equipes".
  final String unitLabel;

  /// "9 de 12 duplas"; sem capacidade definida, "9 duplas".
  final String countLine;

  /// "3 vagas livres", "1 vaga livre", "Lotada, com fila", "Lotada"; nulo sem
  /// capacidade definida.
  final String? spotsLine;
  final EnrolledAlbumTone spotsTone;

  /// "9 de 12" (folha "Categorias"); sem capacidade, "9".
  final String sheetCounter;

  /// Segunda linha no trilho e na folha: "Sua dupla", "3 vagas livres",
  /// "Só feminina", "Fora do seu nível", "Lotada, com fila".
  final String railStatus;
  final EnrolledAlbumTone railTone;

  /// Quem olha pode se inscrever agora (o trilho marca com um visto).
  final bool canEnter;

  final EnrolledAlbumGroup group;

  /// Inscrições confirmadas; a de quem olha vem primeiro.
  final List<EnrolledAlbumTile> tiles;

  /// Vagas depois das inscrições: livres, em confirmação ou o bloco de
  /// categoria vazia.
  final List<EnrolledAlbumSlot> slots;

  /// Visão "Atletas": quem olha primeiro, depois por nome. Vazia em categoria
  /// individual (lá cada bloco já é um atleta).
  final List<EnrolledAlbumPerson> people;

  /// Ação do polegar; nula quando quem olha não tem o que fazer aqui.
  final EnrolledAlbumAction? action;

  /// Por que não há ação: "Aqui só entram duplas masculinas", "Lotada, sem
  /// fila de espera", "Inscrições encerradas". Nula quando há [action] ou
  /// quando não há o que explicar.
  final String? blockedLine;

  /// Texto que o convite compartilha quando quem já está inscrito toca na
  /// vaga livre; nulo quando não há convite.
  final String? inviteMessage;

  /// O controle "Duplas | Atletas" só existe com mais de um atleta por
  /// inscrição e alguém inscrito.
  bool get hasModes => teamSize > 1 && tiles.isNotEmpty;
}

/// Um bloco da grade: uma inscrição confirmada.
@immutable
class EnrolledAlbumTile {
  const EnrolledAlbumTile({
    required this.registrationId,
    required this.titleLines,
    required this.openTitle,
    required this.members,
    required this.semanticLabel,
    this.teamId = '',
    this.rosterLines = const [],
    this.isMine = false,
    this.mineLabel,
    this.profileLabel,
    this.isExpandable = true,
  });

  /// Identidade estável do bloco (chave de animação e de "aberto").
  final String registrationId;

  /// Vazio quando a inscrição não tem equipe gravada.
  final String teamId;

  /// Linhas grandes do bloco fechado: o nome da equipe, ou um atleta por
  /// linha quando ela não tem nome.
  final List<String> titleLines;

  /// Linhas pequenas embaixo: o elenco (equipe com nome) ou nível e cidade
  /// (categoria individual). Vazia quando [titleLines] já são os atletas.
  final List<String> rosterLines;

  /// Título do bloco aberto: nome da equipe, "Sua dupla" ou os primeiros
  /// nomes ("Carol e Dani").
  final String openTitle;

  /// Elenco na ordem da inscrição, com nível e cidade.
  final List<EnrolledAlbumPerson> members;

  /// É a inscrição de quem olha: ocupa a largura toda e vem em destaque.
  final bool isMine;

  /// "Sua dupla", "Sua equipe", "Você"; nulo quando não é dele.
  final String? mineLabel;

  /// "Ver perfil da dupla", "Ver perfil da equipe"; nulo sem perfil para
  /// abrir.
  final String? profileLabel;

  /// Categoria individual não abre no lugar: o toque vai direto ao perfil do
  /// atleta.
  final bool isExpandable;

  final String semanticLabel;
}

/// Um atleta, no bloco aberto, na visão "Atletas" ou na busca.
@immutable
class EnrolledAlbumPerson {
  const EnrolledAlbumPerson({
    required this.uid,
    required this.name,
    required this.fullName,
    required this.initials,
    required this.semanticLabel,
    this.photoUrl,
    this.levelLabel,
    this.city,
    this.isViewer = false,
    this.whereLine,
  });

  final String uid;

  /// O que a tela escreve: o nome inteiro, ou "Você".
  final String name;

  /// Sempre o nome, mesmo quando [name] é "Você" (busca e ordenação).
  final String fullName;
  final String initials;
  final String? photoUrl;

  /// Nível no esporte do torneio ("Intermediário"); nulo sem nível declarado.
  final String? levelLabel;

  /// Só a cidade ("Goiânia"); nula sem cidade no perfil.
  final String? city;
  final bool isViewer;

  /// Só na lista do torneio inteiro: "Feminino Iniciante" ou "Em 3
  /// categorias".
  final String? whereLine;

  final String semanticLabel;
}

/// O que um bloco de vaga representa.
enum EnrolledAlbumSlotKind {
  /// Uma vaga livre (meia largura).
  free,

  /// Várias vagas livres num bloco só (largura toda).
  freeBundle,

  /// Vagas ocupadas por inscrição ainda não confirmada.
  reserved,

  /// Ninguém confirmado na categoria: um bloco alto no lugar da grade.
  empty,
}

/// O que o toque na vaga faz.
enum EnrolledAlbumSlotTap {
  none,

  /// Abre o compartilhar com [EnrolledAlbumCategory.inviteMessage].
  invite,

  /// O mesmo que a ação do polegar.
  action,
}

/// Um bloco tracejado depois das inscrições.
@immutable
class EnrolledAlbumSlot {
  const EnrolledAlbumSlot({
    required this.kind,
    required this.title,
    required this.semanticLabel,
    this.hint,
    this.tap = EnrolledAlbumSlotTap.none,
  });

  final EnrolledAlbumSlotKind kind;

  /// "Vaga livre", "5 vagas livres", "2 vagas em confirmação", "Nenhuma dupla
  /// confirmada ainda".
  final String title;

  /// "Chamar uma dupla", "Entrar nesta vaga", "As 12 vagas estão livres",
  /// "Aguardando pagamento ou parceiro".
  final String? hint;
  final EnrolledAlbumSlotTap tap;
  final String semanticLabel;
}

/// O que o botão laranja faz.
enum EnrolledAlbumActionKind {
  register,
  waitlist,
  continueRegistration,
  myRegistration,
}

/// A ação do polegar para a categoria na tela.
@immutable
class EnrolledAlbumAction {
  const EnrolledAlbumAction({
    required this.kind,
    required this.label,
    required this.categoryId,
  });

  final EnrolledAlbumActionKind kind;

  /// "Inscrever minha dupla", "Inscrever minha equipe", "Fazer minha
  /// inscrição", "Entrar na fila de espera", "Continuar inscrição", "Ver minha
  /// inscrição".
  final String label;
  final String categoryId;
}

/// O que a busca devolve para um texto.
@immutable
class EnrolledAlbumSearchResult {
  const EnrolledAlbumSearchResult({
    required this.query,
    required this.peopleTitle,
    this.people = const [],
    this.entries = const [],
    this.emptyLine,
  });

  /// O texto já aparado; vazio antes de digitar.
  final String query;

  /// "Todos os atletas" antes de digitar, "Atletas" depois.
  final String peopleTitle;
  final List<EnrolledAlbumPerson> people;

  /// Inscrições que batem com o texto; vazia antes de digitar.
  final List<EnrolledAlbumSearchEntry> entries;

  /// "Nada encontrado": a primeira linha é o título e o que vier depois da
  /// quebra de linha é o apoio. Nula quando há resultado.
  final String? emptyLine;
}

/// Uma inscrição encontrada pela busca.
@immutable
class EnrolledAlbumSearchEntry {
  const EnrolledAlbumSearchEntry({
    required this.categoryId,
    required this.categoryName,
    required this.tile,
    required this.titleLines,
    this.rosterLines = const [],
  });

  final String categoryId;
  final String categoryName;
  final EnrolledAlbumTile tile;

  /// As linhas do bloco, marcando quais batem com o texto.
  final List<EnrolledAlbumSearchLine> titleLines;
  final List<EnrolledAlbumSearchLine> rosterLines;
}

@immutable
class EnrolledAlbumSearchLine {
  const EnrolledAlbumSearchLine(this.text, {this.isHit = false});

  final String text;

  /// A linha contém o que foi digitado (fica em destaque; as outras apagam).
  final bool isHit;
}
