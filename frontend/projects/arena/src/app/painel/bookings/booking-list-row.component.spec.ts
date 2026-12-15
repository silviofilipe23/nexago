import { provideZonelessChangeDetection } from '@angular/core';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { PersonPhotoService } from '../ui/person-photo.service';
import type { ArenaBooking } from './arena-booking.model';
import { BookingListRowComponent } from './booking-list-row.component';

const FOTO = 'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7';

function booking(over: Partial<ArenaBooking> = {}): ArenaBooking {
  return {
    id: 'b1',
    arenaId: 'a1',
    athleteId: 'u1',
    courtId: 'c1',
    courtName: 'Quadra 1',
    sportLabel: 'Vôlei',
    dateKey: '2026-12-15',
    startTime: '07:00',
    endTime: '08:00',
    status: 'confirmed',
    attendanceStatus: 'pending',
    customerName: null,
    isRecurring: false,
    recurringBookingId: null,
    classSessionId: null,
    sportCode: null,
    clubSessionId: null,
    scheduleSubscriptionId: null,
    allocationStatus: null,
    amountReais: 80,
    paymentChannel: null,
    paymentStatus: null,
    confirmedParticipants: 1,
    canceledAt: null,
    cancelReason: null,
    createdAt: null,
    couponCode: null,
    couponDiscountReais: null,
    bookedAsProfessor: false,
    professorRelationshipType: null,
    professorDiscountPercent: 0,
    professorDiscountReais: null,
    ...over,
  };
}

/** Linha da lista de Reservas: o avatar abre a foto ampliada sem abrir a reserva junto. */
describe('BookingListRowComponent', () => {
  let fixture: ComponentFixture<BookingListRowComponent>;
  let photos: PersonPhotoService;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [BookingListRowComponent],
      providers: [provideZonelessChangeDetection()],
    }).compileComponents();
    fixture = TestBed.createComponent(BookingListRowComponent);
    photos = TestBed.inject(PersonPhotoService);
    fixture.componentRef.setInput('customer', 'Marcos Souza');
  });

  function host(): HTMLElement {
    return fixture.nativeElement as HTMLElement;
  }

  it('mostra quadra, modalidade, horário e selos', async () => {
    fixture.componentRef.setInput('booking', booking({ isRecurring: true }));
    await fixture.whenStable();

    const text = host().textContent ?? '';
    expect(text).toContain('Marcos Souza');
    expect(text).toContain('Quadra 1 · Vôlei');
    expect(text).toContain('07:00–08:00');
    expect(text).toContain('Mensalista');
    expect(text).toContain('Pendente');
    expect(text).toContain('Ativa');
  });

  it('clicar no avatar com foto abre a foto ampliada e não chega na linha', async () => {
    fixture.componentRef.setInput('booking', booking());
    fixture.componentRef.setInput('photoUrl', FOTO);
    await fixture.whenStable();

    const rowClicks = jasmine.createSpy('rowClick');
    host().addEventListener('click', rowClicks);
    (host().querySelector('ar-avatar') as HTMLElement).click();

    expect(photos.photo()?.name).toBe('Marcos Souza');
    expect(photos.photo()?.meta).toBe('Quadra 1 · 07:00–08:00');
    expect(rowClicks).not.toHaveBeenCalled();
  });

  it('reserva cancelada fica apagada e com status Cancelada', async () => {
    fixture.componentRef.setInput('booking', booking({ status: 'canceled' }));
    await fixture.whenStable();

    expect(host().classList).toContain('canceled');
    expect(host().textContent).toContain('Cancelada');
  });
});
