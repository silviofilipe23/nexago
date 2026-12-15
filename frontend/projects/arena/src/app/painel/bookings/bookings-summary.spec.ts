import { paidSplit, pendingCheckInCount, recurringCustomersNote } from './bookings-summary';

function booking(status: string, attendanceStatus: string, amountReais: number | null) {
  return { status, attendanceStatus, amountReais };
}

describe('pendingCheckInCount', () => {
  it('conta pendente e confirmado, ignora check-in feito, no-show e cancelada', () => {
    const list = [
      booking('confirmed', 'pending', 80),
      booking('confirmed', 'confirmed', 80),
      booking('confirmed', 'checked_in', 80),
      booking('confirmed', 'no_show', 80),
      booking('canceled', 'pending', 80),
    ];
    expect(pendingCheckInCount(list)).toBe(2);
  });
});

describe('paidSplit', () => {
  it('separa reservas com valor das de cortesia/aula, sem contar canceladas', () => {
    const list = [
      booking('confirmed', 'pending', 80),
      booking('confirmed', 'pending', 60),
      booking('confirmed', 'pending', 0),
      booking('confirmed', 'pending', null),
      booking('cancelled', 'pending', 120),
    ];
    expect(paidSplit(list)).toEqual({ paid: 2, free: 2 });
  });
});

describe('recurringCustomersNote', () => {
  it('vazio sem mensalista', () => {
    expect(recurringCustomersNote([])).toBe('');
  });

  it('um cliente aparece pelo nome, mesmo repetido em vários dias', () => {
    expect(recurringCustomersNote(['Turma da Manhã (Ana)', 'Turma da Manhã (Ana) '])).toBe('Turma da Manhã (Ana)');
  });

  it('vários clientes: o primeiro e quantos mais', () => {
    expect(recurringCustomersNote(['Ana', 'Bruno', 'Carla', 'Bruno'])).toBe('Ana +2');
  });
});

