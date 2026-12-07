function run_baseline(seed, tag, numAgents, endYear, overrides)
% run_baseline  --  reference run of Jack's final code (tag jack-final-2026-11-13)
%
%   run_baseline(1)              % reference run, seed 1
%   run_baseline(1, '_repeat')   % same seed again; compares with the reference
%   run_baseline(1, '', 1500)    % 1,500 agents instead of the default 100
%   run_baseline(1, '_fixed', 1500)  % same, after a change; compares with the
%                                    % 1,500-agent reference
%   run_baseline(1, '', [], 1995)    % short check: 100 agents, stop at 1995
%   run_baseline(1, '_fixed', [], 1995)  % compares with the 1995 reference
%
% A run that stops before 2025 carries _to<year> in its file names, so it is
% only ever compared with a reference of the same agent count and end year.
%
%   run_baseline(1, '_alloc600', [], 1995, {'networkParameters.agentPreAllocation', 600})
%                                    % any other parameter override, as name-value
%                                    % pairs. Use a tag: the comparison is against
%                                    % the reference of the same agent count and
%                                    % end year, which has no such override.
%
% Runs midasMainLoop once with no parameter overrides, so the model runs on
% the defaults in readParameters.m. Every setting readParameters takes from
% the environment is set here, so the result does not depend on the shell
% that launches it. The model code itself is not touched.
%
% Writes, in Outputs/baseline/ (git-ignored):
%   baseline_seed<N><tag>.mat              full outputs plus run metadata
%   baseline_seed<N><tag>_fingerprint.txt  size, sum and sum of |x| for every
%                                          numeric output, to 17 significant
%                                          figures. Two runs that agree here
%                                          agree to machine precision.

if nargin < 1, seed = 1; end
if nargin < 2, tag = ''; end
if nargin < 3, numAgents = []; end   % empty = readParameters default (100)
if nargin < 4 || isempty(endYear), endYear = 2025; end   % calibration horizon
if nargin < 5, overrides = {}; end   % name-value pairs, applied by readParameters

%% Settings read from the environment by readParameters.m
settings = struct( ...
    'MIDAS_SSP',           'SSP5', ...
    'MIDAS_END_YEAR',      num2str(endYear), ...
    'MIDAS_LAYERS',        'v1', ...
    'DROUGHT_VARIABILITY', '1', ...
    'AGENT_TRACE',         '0');
names = fieldnames(settings);
for i = 1:numel(names)
    setenv(names{i}, settings.(names{i}));
end

%% Paths: same order as the existing runners, without the deleted override folder
root = fileparts(mfilename('fullpath'));
cd(root);   % readParameters uses paths relative to the repository root
addpath(fullfile(root, 'Application_Specific_MIDAS_Code'));
addpath(fullfile(root, 'Core_MIDAS_Code'));

%% Provenance
[~, commit] = system('git rev-parse --short HEAD');
[~, dirty]  = system('git status --porcelain --untracked-files=no -- "*.m"');   % model code only; ignores MATLAB .asv backups
commit = strtrim(commit);
dirty  = ~isempty(strtrim(dirty));
matlabVersion = version;

%% Reproducibility: fixed seed, single computational thread
rng(seed, 'twister');
maxNumCompThreads(1);

fprintf('\n=== run_baseline: seed %d%s, commit %s%s, MATLAB %s ===\n', ...
    seed, tag, commit, ifelse(dirty, ' (UNCOMMITTED CHANGES)', ''), matlabVersion);
for i = 1:numel(names)
    fprintf('  %-20s %s\n', names{i}, settings.(names{i}));
end

%% Parameter overrides: the model's own mechanism, a table of names and values
pNames = {};
pValues = [];
if isempty(numAgents)
    nLabel = 'default';
else
    pNames{end+1}  = 'modelParameters.numAgents';
    pValues(end+1) = numAgents;
    nLabel = sprintf('%d', numAgents);
end
fprintf('  %-20s %s\n', 'numAgents', nLabel);
for k = 1:2:numel(overrides)
    pNames{end+1}  = overrides{k};      %#ok<AGROW>
    pValues(end+1) = overrides{k+1};    %#ok<AGROW>
    fprintf('  override: %s = %g\n', overrides{k}, overrides{k+1});
end
if isempty(pNames)
    inputs = [];
else
    inputs = table(pNames(:), pValues(:), ...
                   'VariableNames', {'parameterNames', 'parameterValues'});
end
if endYear == 2025
    yLabel = '';
else
    yLabel = sprintf('_to%d', endYear);
end

%% Run
if ~exist(fullfile(root, 'Outputs'), 'dir'), mkdir(fullfile(root, 'Outputs')); end
tic;
outputs = midasMainLoop(inputs, sprintf('baseline_n%s%s_seed%d%s', nLabel, yLabel, seed, tag));
runtime = toc;
fprintf('\nRun finished in %.1f s (%.1f min)\n', runtime, runtime/60);

%% Save
outDir = fullfile(root, 'Outputs', 'baseline');
if ~exist(outDir, 'dir'), mkdir(outDir); end
stem = fullfile(outDir, sprintf('baseline_n%s%s_seed%d%s', nLabel, yLabel, seed, tag));
save([stem '.mat'], 'outputs', 'settings', 'numAgents', 'endYear', 'overrides', 'seed', 'commit', 'dirty', ...
     'matlabVersion', 'runtime', '-v7.3');

%% Fingerprint
fp = fingerprint(outputs);
fid = fopen([stem '_fingerprint.txt'], 'w');
fprintf(fid, '%s', fp);
fclose(fid);
fprintf('\n--- Output fingerprint (field | size | sum | sum of |x|) ---\n%s', fp);

%% Headline numbers
fprintf('\n--- Headline ---\n');
headline(outputs, 'migrations',         'total moves');
headline(outputs, 'distressMigrations', 'total distress moves');
headline(outputs, 'migrationMatrix',    'moves in OD matrix');
if isfield(outputs, 'agentCount_all')
    a = outputs.agentCount_all;   % regions x model years
    fprintf('  agents, all regions:  first year %g, last year %g\n', sum(a(:,1)), sum(a(:,end)));
end

%% Compare a repeat with the reference
if ~isempty(tag)
    refFile = fullfile(outDir, sprintf('baseline_n%s%s_seed%d_fingerprint.txt', nLabel, yLabel, seed));
    if exist(refFile, 'file')
        refText = fileread(refFile);
        same = strcmp(refText, fp);
        fprintf('\n*** THIS RUN vs REFERENCE: %s ***\n', ifelse(same, 'IDENTICAL', 'DIFFERENT'));
        if ~same
            % List the outputs that differ, so a difference confined to one
            % field (say, an array sized by reserved storage) can be told
            % apart from a change in the model's behaviour.
            refLines = splitlines(strtrim(refText));
            newLines = splitlines(strtrim(fp));
            fprintf('Outputs that differ (reference line, then this run):\n');
            for k = 1:max(numel(refLines), numel(newLines))
                r = ''; n = '';
                if k <= numel(refLines), r = refLines{k}; end
                if k <= numel(newLines), n = newLines{k}; end
                if ~strcmp(r, n)
                    fprintf('  ref: %s\n  new: %s\n', r, n);
                end
            end
        end
    else
        fprintf('\nNo reference fingerprint found at %s\n', refFile);
    end
end
fprintf('\nSaved %s.mat\n', stem);
end

%% ------------------------------------------------------------------------
function fp = fingerprint(outputs)
fp = '';
f = sort(fieldnames(outputs));
for i = 1:numel(f)
    x = outputs.(f{i});
    if isnumeric(x) || islogical(x)
        v = double(x(:));
        fp = [fp sprintf('%-28s | %-16s | %.17g | %.17g\n', f{i}, ...
              mat2str(size(x)), sum(v, 'omitnan'), sum(abs(v), 'omitnan'))]; %#ok<AGROW>
    else
        fp = [fp sprintf('%-28s | %-16s | (%s, not fingerprinted)\n', f{i}, ...
              mat2str(size(x)), class(x))]; %#ok<AGROW>
    end
end
end

function headline(outputs, name, label)
if isfield(outputs, name)
    fprintf('  %-22s %g\n', [label ':'], sum(double(outputs.(name)(:)), 'omitnan'));
end
end

function out = ifelse(c, a, b)
if c, out = a; else, out = b; end
end
