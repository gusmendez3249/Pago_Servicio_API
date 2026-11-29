import { subirSiEsLaMismaPagina } from './cabecera';

describe('subirSiEsLaMismaPagina', () => {
  function clicEn(href: string): Event {
    const a = document.createElement('a');
    a.href = href;
    const span = document.createElement('span');
    a.appendChild(span);
    return { target: span } as unknown as Event;
  }

  it('sube al inicio si el enlace es la página actual', () => {
    const espia = vi.spyOn(window, 'scrollTo').mockImplementation(() => undefined);
    subirSiEsLaMismaPagina(clicEn(window.location.pathname));
    expect(espia).toHaveBeenCalledWith(expect.objectContaining({ top: 0 }));
    espia.mockRestore();
  });

  it('no hace nada si el enlace lleva a otra página', () => {
    const espia = vi.spyOn(window, 'scrollTo').mockImplementation(() => undefined);
    subirSiEsLaMismaPagina(clicEn('/otra-pagina-distinta'));
    expect(espia).not.toHaveBeenCalled();
    espia.mockRestore();
  });
});
