function val = sample_lognormal(meanVal, stdVal, stream)
% SAMPLE_LOGNORMAL Losuje wartosc z rozkladu lognormalnego o zadanej
% sredniej i odchyleniu standardowym bez uzycia platnych toolboxow.
%
% Wejscia:
%   meanVal - wartosc oczekiwana > 0 [s]
%   stdVal  - odchylenie standardowe >= 0 [s]
%   stream  - obiekt RandStream (opcjonalny)

    if meanVal <= 0
        error('sample_lognormal:InvalidMean', 'Sredni czas obslugi musi byc dodatni.');
    end
    if stdVal <= 0
        val = meanVal;
        return;
    end

    sigma2 = log(1 + (stdVal^2) / (meanVal^2));
    mu = log(meanVal) - 0.5 * sigma2;
    sigma = sqrt(sigma2);

    if nargin >= 3 && ~isempty(stream)
        z = randn(stream, 1, 1);
    else
        z = randn(1, 1);
    end

    val = exp(mu + sigma * z);
end
