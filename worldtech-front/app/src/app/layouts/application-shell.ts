import { BreakpointObserver } from '@angular/cdk/layout';
import { ChangeDetectionStrategy, Component, ElementRef, computed, inject, input, signal, viewChild } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { NavigationEnd, Router, RouterLink, RouterLinkActive } from '@angular/router';
import { MatSidenavModule } from '@angular/material/sidenav';
import { MatButtonModule } from '@angular/material/button';
import { LucideChevronRight, LucideDynamicIcon, LucideIcon, LucideMenu, LucideUserRound, LucideX } from '@lucide/angular';
import { filter, map } from 'rxjs/operators';
import { ThemePicker } from '../shared/ui/theme-picker';

export interface NavigationItem {
  readonly label: string;
  readonly icon: LucideIcon;
  readonly path?: string;
  /** Actif seulement sur ce chemin exact (entrée d'accueil d'un espace). */
  readonly exact?: boolean;
  /** Intitulé de groupe affiché avant le premier élément du groupe. */
  readonly group?: string;
}

/** Layout only: items are not capabilities and this component grants no access. */
@Component({
  selector: 'wt-application-shell',
  imports: [RouterLink, RouterLinkActive, MatSidenavModule, MatButtonModule, LucideChevronRight, LucideDynamicIcon, LucideMenu, LucideUserRound, LucideX, ThemePicker],
  changeDetection: ChangeDetectionStrategy.OnPush,
  templateUrl: './application-shell.html',
  styleUrl: './application-shell.scss',
})
export class ApplicationShell {
  readonly space = input.required<'client' | 'admin'>();
  readonly items = input.required<readonly NavigationItem[]>();
  readonly preview = input(false);
  protected readonly spaceLabel = computed(() => this.space() === 'admin' ? 'Administration' : 'Espace client');
  protected readonly accountLabel = computed(() => this.space() === 'admin' ? 'Administrateur' : 'Client');
  private readonly breakpoint = toSignal(inject(BreakpointObserver).observe('(max-width: 959px)'));
  protected readonly mobile = computed(() => this.breakpoint()?.matches ?? false);
  protected readonly navigationOpen = signal(false);
  private readonly menuButton = viewChild<unknown, ElementRef<HTMLButtonElement>>('menuButton', { read: ElementRef });

  private readonly router = inject(Router);
  private readonly url = toSignal(this.router.events.pipe(
    filter((event) => event instanceof NavigationEnd),
    map((event) => event.urlAfterRedirects),
  ), { initialValue: this.router.url });

  /** Page courante pour le fil d'Ariane : l'entrée de navigation au chemin le plus long qui correspond. */
  protected readonly currentPage = computed(() => {
    const path = this.url().split(/[?#]/)[0] ?? '';
    const matches = this.items().filter((item) => item.path && (item.exact
      ? path === item.path
      : path === item.path || path.startsWith(`${item.path}/`)));
    return matches.sort((a, b) => (b.path?.length ?? 0) - (a.path?.length ?? 0))[0]?.label ?? '';
  });

  protected startsGroup(index: number): string | undefined {
    const items = this.items();
    const group = items[index]?.group;
    return group && group !== items[index - 1]?.group ? group : undefined;
  }

  protected closeNavigation(): void { this.navigationOpen.set(false); }

  protected restoreNavigationFocus(): void {
    if (this.mobile()) this.menuButton()?.nativeElement.focus();
  }

  protected skip(event: Event, target: HTMLElement): void {
    event.preventDefault();
    target.focus();
    target.scrollIntoView({ block: 'start' });
  }
}
